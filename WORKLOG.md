# Worklog: UPI Payment Reliability
 
A running log of what I did, what broke, and what I learned. I wrote it as I went and tidied it up for GitHub.
 
## Project snapshot
 
- **Business question:** Which banks should the NPCI operations head escalate first for technical reliability?
- **Data:** NPCI UPI Ecosystem Statistics, Top 50 Member Performance (Remitter). That's 12 monthly Excel files, Nov 2025 to Oct 2026.
- **Tools:** Python (pandas), PostgreSQL, Power BI.
- **Status:** Complete. Analysis done, shortlist chosen, two-page Power BI dashboard built, README and documentation written.
 
**Quick glossary**
 
| Term | Meaning |
|---|---|
| Remitter bank | The bank the money leaves from (the payer's bank) |
| BD (business decline) | A payment declined for business reasons, such as low balance or wrong PIN |
| TD (technical decline) | A payment declined for technical reasons on the bank or NPCI side, such as system or network failures |
| Debit reversal | Money was debited but the payment didn't complete, so it has to be reversed |
 
---
 
## Day 1: Getting to know one file
 
**Choosing the source.** My first plan was a repackaged copy of this data on Dataful, but the download turned out to be paid. NPCI publishes the same tables for free, one file per month, so I switched. A few October 2026 figures (for example Bank of Baroda's 1,902.87 million payments and 85.54% approved) matched the Dataful preview, which gave me confidence that it was the same data.
 
**Downloading.** I downloaded 12 files (Nov 2025 to Oct 2026) and saved them so the month could be pulled out of each file name later.
 
**Inspecting October 2026.**
- Row 1 of each file is a title row, and the real headers are in row 2. That's 50 banks plus 2 rows, so 52 rows in Excel.
- Every percentage column was loaded as text (`"89.18%"`), so none of it could be used in calculations.
 
**Converting percentages.** I stripped the `%` sign and converted the columns to floats. Afterwards I checked that Approved % + BD % + TD% adds up to about 100 for every row. It did (99.99 to 100.01), which tells me the numbers are in percent points and the three outcomes cover everything.
 
**The first surprise.** After converting, three cells had become `NaN`. I had used `errors="coerce"`, which turns anything unreadable into a blank without telling you, so I went back to see what was actually there. It was a dash in the original file. The blanks were in the two UDIR columns, and they belonged to two entities that don't look like banks: *Tri O Tech Solutions Private Limited* and *One Mobikwik Systems Limited*.
 
Both show no declines and zero or blank reversals, which is nothing like the banks around them. Mobikwik is a well-known fintech wallet company. I couldn't confirm what Tri O Tech is, so I'm only saying they aren't banks and behave differently.
 
**Decision:** I kept both rows and flagged them with an `is_bank` column instead of deleting them. That way nothing is lost, and I can leave them out of every ranking and benchmark.
 
**Lesson:** `errors="coerce"` is convenient, but it hides problems. Now I check what was lost before moving on.
 
---
 
## Day 2: Loading all 12 files
 
**Schema change.** Sep and Oct 2026 have two extra columns (`UDIR Auto Update SR%`, `UDIR Refund SR%`) that the other ten files don't have. If I combined everything as-is, those columns would be blank for ten months and look like missing data. I don't need them for this question, so I selected the 8 columns common to all files by name.
 
**Loading.** I used `glob` to find the files and `Path.stem` to pull the month from each file name, then stacked everything with one `pd.concat`. The loader also strips stray spaces from headers and maps one alternative spelling of the bank column name, in case a file differs. Result: **600 rows, 50 for every month.**
 
**The second surprise: two numeric columns loaded as text.**
 
*Total Volume.* When I converted it, 46 values became `NaN`. Looking at the originals, I found they all had thousands separators (`"5,514.06"`). They were the biggest banks (the top 7 or 8 each month) in six of the twelve months: Nov, Dec, Jan, Feb, Apr and May. A volume-weighted analysis would have silently lost the banks that matter most. The fix: convert the column to text first, remove the commas, then convert to numbers. Missing values went from 46 to 0.
 
*Total Debit Reversal Count.* 16 values were `NaN`. These were dashes, and all 16 belong to the two non-banks (10 Tri O Tech, 6 Mobikwik). No real bank is missing a reversal count, so I left them blank on purpose. Filling them with 0 would claim they had no reversals, which I can't know.
 
**A mistake I made on the way.** My first attempt at converting the reversal column wiped out real numbers: the blank count jumped to 308 instead of 16. The column mixed real numbers and text, and `.str` methods turn real numbers into blanks. I caught it because I checked `isna().sum()` after converting instead of trusting the dtype. I reloaded and used a safer recipe: convert to text, clean, replace `"-"` with a real blank, then convert.
 
**Lesson:** always compare missing-value counts before and after a conversion. The dtype looking right doesn't prove the data is right.
 
---
 
## Day 3: Fixing bank names
 
**The problem.** The same bank was written differently in different months (the same bank in different capitalisation). Python treats those as different banks, which would split SBI's history in two.
 
**Step 1: normalise case.** I created `bank_key` (stripped, lowercase). I had already stripped spaces before counting, so the drop from **90 distinct names to 57** came entirely from lowercasing. I rebuilt `is_bank` on `bank_key` because the old version missed `ONE MOBIKWIK SYSTEMS LIMITED` in capitals.
 
**Step 2: find names that appear in fewer than 12 months.** Some were real churn (banks moving in and out of the Top 50), but some looked like one bank under two names, because their month counts added up to 12 and never overlapped.
 
**Step 3: test the suspected pairs.** For each group I built a pivot table with months as rows, names as columns and volume as values. A merge was acceptable only if each month had a value under exactly one name and the volume continued smoothly across the switch.
 
| Standard name | Merged from | Evidence |
|---|---|---|
| `karnataka bank` | `karnataka bank ltd.` | Months never overlap, volume continuous |
| `slice small finance bank limited` | `north east small finance bank ltd`, `slice small finance bank limited(north east small finance bank limited)` | Months never overlap, volume continuous |
| `chaitanya godavari grameena bank` | `andhra pradesh grameena bank` | Months never overlap, volume continuous |
| `rajasthan marudhara gramin bank` | `rajasthan gramin bank` | Months never overlap, volume continuous |
 
These merges rest on non-overlapping months and continuous volumes. I didn't confirm the renames from an outside source.
 
**Result:** 52 distinct names (50 banks and 2 non-banks), 0 duplicate bank-month pairs, and each merged bank now appears in all 12 months.
 
**Final table.** `clean_df` has 600 rows and 9 columns: `bank`, `volume_mn`, `approved_pct`, `bd_pct`, `td_pct`, `month`, `reversal_count_mn`, `reversal_success_pct`, `is_bank`. Saved to `data/processed/upi_remitter_clean.csv`.
 
---
 
## Day 4: SQL and first analysis
 
**Loading.** I loaded the clean CSV into PostgreSQL as `upi_remitter_data` (month as a `DATE`, rates as `double precision`) and wrote the queries in `03_analysis_queries.sql`.
 
**Rate vs count.** I ranked banks two ways for October 2026: by technical decline rate and by estimated technical failures (`volume_mn * td_pct / 100`). They disagree a lot. Baroda U.P. Bank has the highest TD% (2.27%) but only ranks 7th by failures (about 2.76 million). SBI's rate is 1.09%, yet on 7,160 million payments that's about 78 million failures, the most of any bank. A rate tells me how reliable a bank is per payment, while a count tells me how many payments were affected. The escalation list needs both.
 
**Cross-check.** I recomputed the SQL results in pandas and they matched.
 
**Extreme values.**
- Reversal success of exactly 100%: DBS (Apr 2026), and HDFC, Slice, AU and Ujjivan (all Aug 2026).
- Reversal success of exactly 0%: Maharashtra Gramin Bank (Aug 2026).
- TD above 3%: 17 bank-months across 7 banks.
 
**August 2026 reversals.** Five of those six extreme reversal values fall in August, and August had the lowest median reversal success of the year (84.26%). Maharashtra Gramin Bank's 0% sits on about 94,000 reversals, too many to dismiss as a small-sample fluke. I can't tell from the data whether it's a reporting quirk or something real, so I'll treat August reversal figures with caution.
 
**Repeat high-TD banks.** Seven banks went above 3% TD at least once. Baroda U.P. Bank did it in five of its nine months in the Top 50 (peak 10.17% in Mar 2026). Rajasthan Marudhara Gramin Bank and Telangana Grameena Bank did it in three months each. All of them are small compared with SBI.
 
**SBI vs other large banks.** SBI's TD rate ranged from 0.04% (Feb 2026) to 1.09% (Oct 2026). HDFC and Axis stayed low and stable, and ICICI had occasional spikes. One year isn't enough to call a persistent upward trend.
 
**Top five by estimated failures.** SBI is in the monthly top five in 11 of 12 months, PNB in 8, India Post Payments Bank and Union Bank of India in 6 each. Counts add up to 60. Size drives most of it, but 7 of 60 slots went to small banks with high rates (Baroda U.P. 3, Rajasthan Marudhara 2, Telangana 1, NSDL 1).
 
---
 
## Task log
 
| # | Task | What I found |
|---|---|---|
| 1 | Download one NPCI file and inspect its structure | Right table is Top 50 Member Performance, Remitter. 52 rows in Excel (title, header, 50 banks) |
| 2 | Download all 12 months | 12 files, none failed |
| 3 | Load one file in pandas | 50 rows, 10 columns. Percentages loaded as text |
| 4 | Convert percentage columns to numbers | Done. Values are in percent points (89.18, not 0.8918) |
| 5 | Verify the conversion | No hidden damage in main columns. Approved + BD + TD is about 100 |
| 6 | Investigate the 3 blanks | Dashes in the UDIR columns, belonging to two non-bank entities |
| 7 | Scan all 50 names | 48 banks and 2 non-banks |
| 8 | Flag non-banks | `is_bank` column created |
| 9 | Load all 12 files into one table | 600 rows, 50 per month |
| 10 | Find what the volume blanks were | 46 values with thousands commas, all from the largest banks, in 6 months |
| 11 | Fix volume | 0 missing |
| 12 | Investigate reversal blanks | 16 dashes, all from the 2 non-banks. Kept as blank |
| 13 | Standardise names (case) | 90 distinct names down to 57 |
| 14 | Test names appearing in fewer than 12 months | 4 groups tested with pivot tables, all passed |
| 15 | Apply the merges | 52 names, 0 duplicates |
| 16 | Final numeric checks | Percentages sum to about 100 in all 600 rows. Ranges all within 0 to 100 |
| 17 | Build `clean_df` | 600 rows, 9 columns, snake_case names. Saved to `data/processed/upi_remitter_clean.csv` |
| 18 | Load into PostgreSQL | Table `upi_remitter_data` created and queried |
| 19 | First SQL queries | Monthly weighted rates, top banks by TD% and by estimated failures. Rate and count rankings differ a lot |
| 20 | Data dictionary | Written up in `DATA_DOCUMENTATION.md` |
| 21 | Check extreme values | 6 rows with reversal success of 0 or 100, 17 bank-months with TD above 3% |
| 22 | Cross-check pandas vs SQL | Results match |
| 23 | August 2026 reversal reporting | Unusual month. Cause unknown, treat with caution |
| 24 | Repeat high-TD banks | 7 banks, Baroda U.P. is the most frequent (5 months) |
| 25 | SBI vs HDFC, ICICI, Axis | SBI's TD rate swings widely, no persistent trend |
| 26 | Top five banks by estimated failures each month | SBI 11 of 12 months, PNB 8, India Post and Union 6 each |
| 27 | Parse `month` as a date in notebook 03 | `dayfirst=True`, 12 first-of-month dates, sorts correctly |
| 28 | Test whether Uttar Pradesh Gramin and Baroda U.P. are one bank | Months never overlap and volumes are continuous, but both are absent in Jan 2026. Public sources say Baroda U.P. merged into UP Gramin in May 2025, yet NPCI lists them separately. Kept separate, to be checked in a sensitivity run |
| 29 | Fix the repeat-offender table | Averages over all months. 7 banks average 0.7 to 1.6% of SBI's volume |
| 30 | August 2026 reversal check against each bank's own history | HDFC's 100% fits its trend. Maharashtra Gramin's 0% is far outside its 37 to 60% range. August counts are low for most of the five |
| 30b | Compare March and June reversal figures | 47 of 48 banks identical, 0 matches in any other month pair |
| 30c | Check raw files and NPCI site | Identical there too, so it is in NPCI's published data |
| 30d | Find the one non-matching bank | J&K Bank: count 0.6 in both, success 80.75 vs 80.8, effectively the same |
| 31 | Escalation metric: failure share vs volume share per bank-month | Shares sum to 100 each month. Ratio equals bank TD% divided by market TD% |
| 32 | August median excluding March and June | August is still the lowest (84.26% vs 86.80% in February) |
| 33 | Shortlist: ratio above 2 in half the months and TD above 1% in at least 3 months | 11 candidates. First wave: Central Bank of India, Baroda U.P., Rajasthan Marudhara, NSDL Payments Bank, Telangana Grameena |
| 34 | Bank-level August comparison | 33 of 48 banks lower than their own median, 16 by more than 10 points, 9 by more than 50 |
| 35 | Export tables for Power BI | monthly_metrics 580 rows, bank_escalation_summary 50 rows, clean data 600 rows with ISO dates |
| 36 | Power BI page 1: market trend | Weighted BD and TD by month, monthly estimated failures, three headline cards. Matches the SQL results (Nov 2025 BD 8.04%, Oct 2026 TD 0.465%) |
| 37 | Power BI page 2: escalation | Tier column (Escalate first, Watchlist, Not flagged), tables for both tiers, bar chart, scatter of failures vs rate for all 50 banks |
| 38 | Package the repo | Folder structure, relative paths, screenshots, README |
 
**Escalation result.** Count and rate point to different banks. SBI, PNB, India Post and Canara have the biggest counts but near-average rates, so they aren't escalated first. The five banks above combine real volume with a persistently high rate. Baroda U.P. is 6th by impact either way if combined with Uttar Pradesh Gramin Bank. Seven of the eleven candidates are regional rural banks by name, but the data can't explain why.
 
---
 
## Lessons I'm taking away
 
- **Check missing-value counts before and after every conversion.** Two separate bugs (46 volumes and 308 reversal values) would have silently changed the results.
- **A column type that looks right doesn't prove the data is right.** The duplicated March and June reversal figures only showed up when I compared the months row by row.
- **Rate and count answer different questions.** Neither alone gives a fair escalation list.
- **Test a suspected merge with evidence, and say so when the evidence is inconclusive.** The Baroda U.P. and Uttar Pradesh Gramin question stayed open, so I checked that the answer didn't depend on it.
- **Keep earlier conclusions visible.** Where later analysis showed an early conclusion was too narrow (the August reversal data), I left the first note in place and added the wider finding.
- **Drop analysis that doesn't change the decision.** I stopped investigating the cause of the August reversal data once it was clear it didn't affect the escalation shortlist.
 
---
 
## Decisions and known limitations
 
- **Top 50 only.** The list changes month to month, so some banks have fewer than 12 months (for example RBL has 6 and Uttar Pradesh Gramin Bank has 2). I won't judge trends for banks with short histories.
- **Monthly aggregates only.** There are no transaction-level data, reason codes or time-of-day breakdowns, so I can't say *why* a bank had technical declines.
- **Non-banks excluded from analysis.** Tri O Tech and Mobikwik are kept in the data but flagged. Their numbers (no declines, zero or blank reversals) don't behave like banks, and I couldn't confirm what Tri O Tech is.
- **UDIR columns dropped.** They exist only in Sep and Oct 2026.
- **Name merges are inferred** from non-overlapping months and continuous volumes, not confirmed externally.
- **Uttar Pradesh Gramin Bank (2 months) and Baroda U.P. Bank (9 months)** may be one entity (inconclusive). Kept separate. Combining them gives about 39.8 million failures, still 6th by impact, so the shortlist doesn't change.
- **March and June 2026 reversal figures are identical** in NPCI's published data, so both months are excluded from reversal analysis.
- **Month format:** the first version of the CSV stored `month` as text in `DD-MM-YYYY` form, which sorts wrongly. It is now exported as ISO dates and loaded with `parse_dates`.
- **August 2026 reversal data** looks unusual and should be treated with caution.
- **Percentages are rounded** by NPCI, so row sums land between 99.99 and 100.01.
 
---
 
## What I still need to do
 
- [x] Clean and combine 12 months of data
- [x] Build `clean_df` and load it into SQL
- [x] First SQL queries and extreme-value checks
- [x] Data dictionary and README
- [x] Tidy notebook 03: parse `month` as a date, fix the repeat-offender averages and conclusion
- [x] Test whether Uttar Pradesh Gramin Bank and Baroda U.P. Bank are one bank (inconclusive, kept separate)
- [x] Record the conclusion for the monthly BD and TD trend (SQL query 1): weighted BD rose 8.0% to 11.0%, TD flat at 0.2 to 0.5%
- [x] Check the five August 2026 reversal cases against each bank's own history
- [x] Investigate identical March and June reversal figures (NPCI's published data, both months excluded)
- [x] Recompute the August median reversal success excluding March and June
- [x] Build one ranking that combines failure rate and failure volume
- [x] Export tables for Power BI
- [x] Power BI dashboard (two pages)
- [x] Final README, data documentation and worklog
- [x] Push to GitHub with relative paths and dashboard screenshots
- [x] Resume and LinkedIn bullets, interview preparation
- [ ] Push to GitHub with relative paths and dashboard screenshots
- [ ] Resume and LinkedIn bullets, interview preparation
 

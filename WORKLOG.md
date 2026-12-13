# Worklog: UPI Payment Reliability
 
A running log of what I did, what broke, and what I learned while cleaning the data. I wrote it as I went and tidied it up for GitHub.
 
## Project snapshot
 
- **Business question:** Which banks should the NPCI operations head escalate first for technical reliability?
- **Data:** NPCI UPI Ecosystem Statistics, Top 50 Member Performance (Remitter). That's 12 monthly Excel files, Nov 2025 to Oct 2026.
- **Tools:** Python (pandas), SQL (MySQL/PostgreSQL), Power BI later.
- **Status:** Data cleaning done. SQL analysis is next.
 
**Quick glossary**
 
| Term | Meaning |
|---|---|
| Remitter bank | The bank the money leaves from (the payer's bank) |
| BD (business decline) | A payment declined for business reasons, such as low balance or wrong PIN |
| TD (technical decline) | A payment declined for technical reasons on the bank or NPCI side, such as system or network failures |
| Debit reversal | Money was debited but the payment didn't complete, so it has to be reversed |
 
---
 
## Day 1: Getting to know one file
 
**Choosing the source.** My first plan was a repackaged copy of this data on Dataful, but the download turned out to be paid. NPCI publishes the same tables for free, one file per month, so I switched. I checked that the October 2026 numbers matched what I'd seen on Dataful before trusting it.
 
**Downloading.** I downloaded 12 files (Nov 2025 to Oct 2026) and renamed them `upi_remitter_YYYY_MM.xlsx`, so I could pull the month out of the file name later.
 
**Inspecting October 2026.**
- Row 1 of each file is a title ("UPI Remitter Members - Top 50 Members (Oct'26)"), and the real headers are in row 2. That's 50 banks plus 2 rows, so 52 rows in Excel.
- Every percentage column was loaded as text (`"89.18%"`), so none of it could be used in calculations.
 
**Converting percentages.** I stripped the `%` sign and converted the columns to floats. Afterwards I checked that Approved % + BD % + TD% adds up to about 100 for every row. It did (99.99 to 100.01), which tells me the numbers are in percent points and the three outcomes cover everything.
 
**The first surprise.** After converting, three cells had become `NaN`. I had used `errors="coerce"`, which turns anything unreadable into a blank without telling you, so I went back to see what was actually there. It was a dash in the original file. The blanks were in the two UDIR columns, and they belonged to two entities that don't look like banks: *Tri O Tech Solutions Private Limited* and *One Mobikwik Systems Limited*.
 
Both show 100% approved, 0% BD, 0% TD and 0 reversals despite large volumes, which is nothing like the banks around them. Mobikwik is a well-known fintech wallet company. I couldn't confirm what Tri O Tech is, so I'm only saying they aren't banks and behave differently.
 
**Decision:** I kept both rows and flagged them with an `is_bank` column instead of deleting them. That way nothing is lost, and I can leave them out of every ranking and benchmark.
 
**Lesson:** `errors="coerce"` is convenient, but it hides problems. Now I check what was lost before moving on.
 
---
 
## Day 2: Loading all 12 files
 
**Schema change.** Sep and Oct 2026 have two extra columns (`UDIR Auto Update SR%`, `UDIR Refund SR%`) that the other ten files don't have. If I combined everything as-is, those columns would be blank for ten months and look like missing data. I don't need them for this question, so I selected the 8 columns common to all files by name. I'll mention this in the README as a limitation.
 
**Loading.** I used `glob` to find the files and `Path.stem` to pull the month from each file name, then stacked everything with one `pd.concat`. I also added a small step to standardise column headers, since one file wrote a header differently. Result: **600 rows, 50 for every month.**
 
**The second surprise: two numeric columns loaded as text.**
 
*Total Volume.* When I converted it, 46 values became `NaN`. Looking at the originals, I found they all had thousands separators (`"5,514.06"`). They were exactly the biggest banks (SBI, HDFC, Baroda, Union, PNB, Canara, Kotak, Axis) in seven of the twelve months. A volume-weighted analysis would have silently lost the banks that matter most. The fix: convert the column to text first, remove the commas, then convert to numbers. Missing values went from 46 to 0.
 
*Total Debit Reversal Count.* 16 values were `NaN`. These were dashes, and all 16 belong to the two non-banks. No real bank is missing a reversal count, so I left them blank on purpose. Filling them with 0 would claim they had no reversals, which I can't know.
 
**A mistake I made on the way.** My first attempt at converting the reversal column wiped out real numbers: the blank count jumped to 308 instead of 16. The column mixed real numbers and text, and `.str` methods turn real numbers into blanks. I caught it because I checked `isna().sum()` after converting instead of trusting the dtype. I reloaded and used a safer recipe: convert to text, clean, replace `"-"` with a real blank, then convert.
 
**Lesson:** always compare missing-value counts before and after a conversion. The dtype looking right doesn't prove the data is right.
 
---
 
## Day 3: Fixing bank names
 
**The problem.** The same bank was written differently in different months (`State Bank Of India` vs `State Bank of India`, `Hdfc Bank Ltd.` vs `HDFC Bank Ltd.`). Python treats those as different banks, which would split SBI's history in two.
 
**Step 1: normalise case.** I created `bank_key` (stripped, lowercase). Distinct names dropped from **90 to 57**. I also found a name with a trailing newline character (`Slice Small Finance Bank Limited\n`), which `.strip()` removed. I rebuilt `is_bank` on `bank_key` because the old version missed `ONE MOBIKWIK SYSTEMS LIMITED` in capitals.
 
**Step 2: find names that appear in fewer than 12 months.** Fourteen names did. Some were real churn (banks moving in and out of the Top 50), but some looked like one bank under two names, because their month counts added up to 12 and never overlapped.
 
**Step 3: test the suspected pairs.** For each group I built a pivot table with months as rows, names as columns and volume as values. A merge was acceptable only if each month had a value under exactly one name and the volume continued smoothly across the switch.
 
| Standard name | Merged from | Evidence |
|---|---|---|
| `karnataka bank` | `karnataka bank ltd.` | Name switch in Aug 2026, volume 168.2 to 171.8 |
| `slice small finance bank limited` | `north east small finance bank ltd`, `slice small finance bank limited(north east small finance bank limited)` | Fills gaps in Mar and Jun with volumes that fit the trend |
| `chaitanya godavari grameena bank` | `andhra pradesh grameena bank` | Switch in Jan 2026, volume 39.7 to 43.4 |
| `rajasthan marudhara gramin bank` | `rajasthan gramin bank` | Switch in Jan 2026, volume 54.9 to 57.4 |
 
These merges rest on non-overlapping months and continuous volumes. I didn't confirm the renames from an outside source, so I'll say that in the README.
 
**Result:** 52 distinct names, 0 duplicate bank-month pairs, and each merged bank now appears in all 12 months.
 
**Final table.** `clean_df` has 600 rows and 9 columns: `bank`, `volume_mn`, `approved_pct`, `bd_pct`, `td_pct`, `month`, `reversal_count_mn`, `reversal_success_pct`, `is_bank`.
 
---
 
## Task log
 
| # | Task | What I found |
|---|---|---|
| 1 | Download one NPCI file and inspect its structure | Right table is Top 50 Member Performance, Remitter. 52 rows in Excel (title, header, 50 banks) |
| 2 | Download all 12 months | 12 files, none failed. Renamed to `upi_remitter_YYYY_MM.xlsx` |
| 3 | Load one file in pandas | 50 rows, 10 columns. Percentages loaded as text |
| 4 | Convert percentage columns to numbers | Done. Values are in percent points (89.18, not 0.8918) |
| 5 | Verify the conversion | No hidden damage in main columns. Approved + BD + TD is about 100 |
| 6 | Investigate the 3 blanks | Dashes in the UDIR columns, belonging to two non-bank entities |
| 7 | Scan all 50 names | 48 banks and 2 non-banks |
| 8 | Flag non-banks | `is_bank` column created |
| 9 | Load all 12 files into one table | 600 rows, 50 per month |
| 10 | Find what the volume blanks were | 46 values with thousands commas, all from the largest banks |
| 11 | Fix volume | 0 missing, SBI Nov 2025 = 5514.06 |
| 12 | Investigate reversal blanks | 16 dashes, all from the 2 non-banks. Kept as blank |
| 13 | Standardise names (case) | 90 distinct names down to 57 |
| 14 | Test names appearing in fewer than 12 months | 4 groups tested with pivot tables, all passed |
| 15 | Apply the merges | 52 names, 0 duplicates |
| 16 | Final numeric checks | Percentages sum to about 100 in all 600 rows. Ranges all within 0 to 100 |
| 17 | Build `clean_df` | 600 rows, 9 columns, snake_case names. Saved to `data/processed/upi_remitter_clean.csv` |
 
---
 
## Decisions and known limitations
 
- **Top 50 only.** The list changes month to month, so some banks have fewer than 12 months (for example RBL has 6 and Uttar Pradesh Gramin Bank has 2). I won't judge trends for banks with short histories.
- **Monthly aggregates only.** There are no transaction-level data, reason codes or time-of-day breakdowns, so I can't say *why* a bank had technical declines.
- **Non-banks excluded from analysis.** Tri O Tech and Mobikwik are kept in the data but flagged. Their numbers (100% approved, no declines or reversals) don't behave like banks, and I couldn't confirm what Tri O Tech is.
- **UDIR columns dropped.** They exist only in Sep and Oct 2026.
- **Name merges are inferred** from non-overlapping months and continuous volumes, not confirmed externally.
- **Percentages are rounded** by NPCI, so row sums land between 99.99 and 100.01.
 
---
 
## What I still need to do
 
- [x] Clean and combine 12 months of data
- [x] Build `clean_df`
- [ ] Load into SQL and repeat the integrity checks there
- [ ] First queries: monthly volume-weighted TD% and BD%, top banks by TD rate and by failed technical transactions
- [ ] Check the extreme values (very high TD, 0 or 100% reversal success)
- [ ] Data dictionary
- [ ] Decide how to rank banks fairly (rate vs count vs excess over peers) once I've seen the data
- [ ] Power BI dashboard
- [ ] Final insights, recommendations and README
 

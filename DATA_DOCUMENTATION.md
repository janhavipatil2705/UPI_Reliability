# Data Documentation: UPI Remitter Bank Performance
 
This file describes the data behind the project: where it came from, what each column means, what was wrong with it and how I fixed it, and what it can and cannot tell us.
 
## 1. At a glance
 
| | |
|---|---|
| Source | NPCI, UPI Ecosystem Statistics, "Top 50 Member Performance", Remitter table |
| Publisher | National Payments Corporation of India (NPCI) |
| Type | Real, aggregated monthly statistics. Not synthetic, and not transaction-level |
| Period | November 2025 to October 2026 (12 months) |
| Grain | One row per bank per month |
| Size | 600 rows x 9 columns (50 entries x 12 months) |
| How collected | Downloaded by hand from NPCI's website, one Excel file per month, in December 2026 |
| Clean file | `data/processed/upi_remitter_clean.csv` (month stored as `YYYY-MM-DD`) |
| SQL table | `upi_remitter_data` (PostgreSQL) |
 
Source page: https://www.npci.org.in/product/ecosystem-statistics/upi. Choose the year and month, open the *Top 50 Member Performance* tab, select *Remitter*, and click Download.
 
I haven't checked NPCI's terms for reusing or republishing these files. Credit NPCI whenever you use the data, and check the site's terms before redistributing the raw Excel files.
 
## 2. What the data measures
 
A **remitter bank** is the bank the money leaves from, meaning the payer's bank. Every month NPCI publishes, for the 50 remitter banks with the most UPI volume, how many payments their customers started and what happened to them.
 
Each payment ends in one of three ways, so `approved_pct + bd_pct + td_pct` is 100 for every row (within rounding):
 
- **Approved**: the payment went through.
- **Business decline (BD)**: declined for business reasons or because of customer behaviour, such as insufficient balance, a wrong PIN or a transaction limit.
- **Technical decline (TD)**: declined for technical reasons on the bank or NPCI side, such as an unavailable system or a network problem.
 
A **debit reversal** is a case where a customer's account was debited but the payment did not complete, so the money has to be returned. `reversal_success_pct` is how many of those cases were reversed successfully. I describe these two reversal columns in my own words from their names and NPCI's table headings. I haven't confirmed NPCI's exact definition, so check NPCI's page before quoting them formally.
 
The table is by **bank**, not by UPI app (PhonePe, Google Pay and so on). It can't tell us whether a failure came from the app, the bank or NPCI's own system.
 
## 3. Data dictionary
 
| Column | Type | Meaning | Unit | Example | Known issues |
|---|---|---|---|---|---|
| `bank` | text | Remitter bank name, lowercased, with renamed banks merged into one name | n/a | `state bank of india` | 52 distinct values: 50 banks and 2 non-banks. Not every name has 12 months (section 7) |
| `month` | date | First day of the month the figures refer to | date | `2026-10-01` | Taken from the file name. Always parse as a date, because as text it sorts wrongly (section 9) |
| `volume_mn` | float | Total payments started by this bank's customers that month, including declined ones | millions of transactions | `5514.06` | Written with thousands commas in 6 months of raw files (46 values), now fixed |
| `approved_pct` | float | Share of `volume_mn` that was approved | percent points (89.18, not 0.8918) | format only | Rounded by NPCI to 2 decimals |
| `bd_pct` | float | Share of `volume_mn` declined for business reasons | percent points | format only | Rounded by NPCI |
| `td_pct` | float | Share of `volume_mn` declined for technical reasons | percent points | format only | Rounded to 2 decimals, so small values carry large relative error (0.02 could be 0.015 to 0.025) |
| `reversal_count_mn` | float | Number of debit-reversal cases | millions | format only | NULL in 16 rows, all for the two non-bank entities |
| `reversal_success_pct` | float | Share of reversal cases that were reversed successfully | percent points | format only | August 2026 looks unusual (section 5, issue 9). March and June 2026 are identical copies (issue 10), so use only the other 10 months |
| `is_bank` | boolean | Project flag, not an NPCI field: `FALSE` for the two entities that don't look like banks | n/a | `TRUE` | 580 rows `TRUE`, 20 rows `FALSE` |
 
## 4. Raw file layout
 
Each monthly Excel file has:
 
- A **title row** on row 1, for example "UPI Remitter Members - Top 50 Members (Oct'26)".
- The real **column headers** on row 2.
- **50 data rows**, so 52 rows in Excel.
 
The raw columns are `Sr. No.`, `UPI Remitter Banks`, `Total Volume (In Mn)`, `Approved %`, `BD %`, `TD%`, `Total Debit Reversal Count (In Mn)` and `Debit Reversal Success %`.
 
The **September and October 2026** files also have `UDIR Auto Update SR%` and `UDIR Refund SR%`. The other ten files don't. I dropped both columns because they don't exist for most of the period and aren't needed for the business question.
 
`Sr. No.` is the rank by volume within each month. I left it out of the clean table, because rank can be recomputed from `volume_mn`.
 
## 5. Data quality log
 
| # | Issue | Where | Size | What I did |
|---|---|---|---|---|
| 1 | Percentages stored as text with a `%` sign (`"89.18%"`) | All files | All percentage cells | Removed the sign and converted to numbers |
| 2 | Thousands separators in volume (`"5,514.06"`), so the column loaded as text | Nov 2025, Dec 2025, Jan, Feb, Apr, May 2026 | 46 values, all among the largest banks | Converted the column to text, removed commas, converted to numbers. Missing values went from 46 to 0 |
| 3 | Dashes in the reversal-count column | Tri O Tech (10 rows) and Mobikwik (6 rows) | 16 values | Kept as NULL on purpose. Zero would claim there were no reversals, which I can't know |
| 4 | Same bank written in different capitalisation (for example `State Bank Of India` vs `State Bank of India`) | Several months | 90 spellings reduced to 57 names | Lowercased and stripped spaces into `bank_key` |
| 5 | Banks renamed during the period | Four banks (table below) | 5 old names merged into 4 | Merged where months never overlapped and volume continued smoothly |
| 6 | Two entities that don't look like banks | Tri O Tech Solutions Private Limited, One Mobikwik Systems Limited | 20 rows | Kept, and flagged with `is_bank = FALSE` |
| 7 | Extra columns in two files | Sep and Oct 2026 | 2 columns | Dropped |
| 8 | Rounding | All files | Row sums between 99.99 and 100.01 | Accepted as rounding |
| 9 | Unusual reversal figures | August 2026 | 5 of the 6 rows with reversal success of exactly 0 or 100 | Not changed. Treat August reversal figures with caution |
| 10 | **Reversal columns for March and June 2026 are identical.** For 47 of 48 banks both `reversal_count_mn` and `reversal_success_pct` match exactly. The 48th (J&K Bank) has the same count (0.6) and success of 80.75 vs 80.8, which is the same figure at different rounding. No other pair of consecutive months has any match, and `td_pct` matches for only 1 of 48 banks across these two months, so only the reversal columns are affected | March and June 2026 | 48 banks x 2 columns | The raw Excel files and the NPCI website show the same identical values, so this is in NPCI's published data, not our loading. Which month is correct (if either) is unknown. **Excluded both months from any reversal analysis**, leaving 10 valid months. TD, BD and volume are unaffected |
 
**Name merges.** These rest on two checks: each month has a value under exactly one of the names, and the volume continues smoothly across the switch. I didn't confirm the renames from an outside source.
 
| Standard name | Merged from | Switch |
|---|---|---|
| `karnataka bank` | `karnataka bank ltd.` | Non-overlapping months |
| `slice small finance bank limited` | `north east small finance bank ltd`, `slice small finance bank limited(north east small finance bank limited)` | Non-overlapping months |
| `chaitanya godavari grameena bank` | `andhra pradesh grameena bank` | Non-overlapping months |
| `rajasthan marudhara gramin bank` | `rajasthan gramin bank` | Non-overlapping months |
 
**The two non-bank entities.** Both show no declines and blank or zero reversal counts, which is nothing like the banks around them (check the rows in your notebook before quoting exact figures). Mobikwik is a known fintech wallet company. I couldn't confirm what Tri O Tech is. I kept both rows so nothing is lost, but they are excluded from every ranking and benchmark. In the raw files the reversal count for these two entities is a dash in 16 rows and `0.0` in 4 rows, including Oct 2026.
 
## 6. Checks on the final table
 
| Check | Result |
|---|---|
| Rows | 600 |
| Rows per month | 50 in each of the 12 months |
| Distinct names | 52 (50 banks, 2 non-banks) |
| Duplicate bank-month pairs | 0 |
| Missing values | 16, all in `reversal_count_mn` |
| `approved + bd + td` | 99.99 to 100.01 on every row |
| Rows with reversal count of exactly 0 | 4, all from the two non-banks |
 
Value ranges across all 600 rows (including the non-banks):
 
| Column | Min | Max |
|---|---|---|
| `volume_mn` | 24.65 | 7160.29 |
| `approved_pct` | 72.56 | 100 |
| `bd_pct` | 0 | 26.97 |
| `td_pct` | 0 | 10.17 |
| `reversal_count_mn` | 0 | 23.23 |
| `reversal_success_pct` | 0 | 100 |
 
## 7. Coverage: which banks appear in all 12 months
 
46 of the 50 banks appear in all 12 months, and so does Tri O Tech. The rest, listed below, move in and out of NPCI's Top 50 list, so I don't judge trends for them.
 
| Name | Months present | Type |
|---|---|---|
| `uttar pradesh gramin bank` | 2 | Bank |
| `rbl bank ltd.` | 6 | Bank |
| `one mobikwik systems limited` | 8 | Non-bank |
| `baroda u.p. bank` | 9 | Bank |
| `sarva haryana gramin bank` | 11 | Bank |
 
## 8. Derived measures used in the analysis
 
- **Volume-weighted TD% for a month** = `SUM(volume_mn * td_pct) / SUM(volume_mn)`, over banks only. The same formula works for BD%. Weighting by volume means a large bank counts for more than a small one, as it should.
- **Estimated technical declines (millions)** = `volume_mn * td_pct / 100`. This is an estimate because NPCI rounds `td_pct` to two decimals.
- **Months in the top five** = in how many months a bank is among the five banks with the highest estimated technical declines.
 
### Derived tables (created in notebook 03)
 
| File | Grain | Rows | Columns |
|---|---|---|---|
| `monthly_metrics.csv` | bank x month, banks only | 580 | `month`, `bank`, `estimated_failures`, `total_monthly_failures`, `failure_share`, `volume_mn`, `total_monthly_volume`, `volume_share`, `ratio` |
| `bank_escalation_summary.csv` | bank, banks only | 50 | `bank`, `months_present`, `total_est_failures_mn`, `avg_ratio`, `months_ratio_over_2`, `avg_td_pct`, `months_td_over_1`, `impact_rank` |
 
`ratio` is `failure_share / volume_share`, which equals the bank's TD% divided by the market's volume-weighted TD% for that month. A ratio of 1 means the bank fails as often as the market average. Because the market rate is low (about 0.2 to 0.5%), a ratio above 2 can mean a TD of only about 0.6%, so the shortlist also requires TD above 1% in at least three months.
 
## 9. Known limitations
 
- **Top 50 only.** Banks outside the list in a given month are invisible, and the list changes.
- **Monthly aggregates.** There are no transaction-level records, reason codes or time-of-day details, so the data can't explain *why* a decline happened.
- **Twelve months only.** One year can't show seasonality or a long-term trend.
- **Renames are inferred** from months and volumes, not confirmed externally.
- **Possible link between two names.** `uttar pradesh gramin bank` (Nov and Dec 2025) and `baroda u.p. bank` (Feb to Oct 2026) never overlap and their volumes and TD rates look continuous, but neither appears in January 2026. Public sources say Baroda U.P. Bank was merged into Uttar Pradesh Gramin Bank effective 1 May 2025, but NPCI lists them separately, so I couldn't confirm they are one entity here. They are kept as separate banks. I checked the escalation ranking both ways: combining them gives about 39.8 million estimated failures over 11 months, which is still 6th by impact, so the shortlist is unchanged.
- **Month format.** The first version of the clean CSV stored `month` as text in `DD-MM-YYYY` form, which sorts in the wrong order. Notebook 03 now parses it as a date and re-exports the CSV with ISO dates (`YYYY-MM-DD`). Load it with `parse_dates=["month"]`.
- **Reversal data in August 2026** looks unusual and may reflect how it was reported rather than real behaviour. Maharashtra Gramin Bank reports 0% that month against 37 to 60% in other months, and the reporting counts are at or near annual lows for most of the five banks that hit 0 or 100.
- **Reversal data for March and June 2026 is duplicated** (issue 10). We don't know which month, if either, holds the real figures, so both are excluded from reversal analysis.
 
## 10. Loading the data into PostgreSQL
 
An example table definition. Adjust it if your table differs.
 
```sql
CREATE TABLE upi_remitter_data (
    bank                  VARCHAR(50),
    volume_mn             DOUBLE PRECISION,
    approved_pct          DOUBLE PRECISION,
    bd_pct                DOUBLE PRECISION,
    td_pct                DOUBLE PRECISION,
    month                 DATE,
    reversal_count_mn     DOUBLE PRECISION,
    reversal_success_pct  DOUBLE PRECISION,
    is_bank               BOOLEAN
);
 
\copy upi_remitter_data FROM 'upi_remitter_clean.csv' WITH (FORMAT csv, HEADER true);
```
 
An unquoted empty cell in a CSV is loaded as NULL, which is what we want for the 16 missing reversal counts.
 
Checks to run after loading:
 
```sql
SELECT COUNT(*) FROM upi_remitter_data;                                   -- 600
SELECT month, COUNT(*) FROM upi_remitter_data GROUP BY month ORDER BY 1;  -- 12 rows, 50 each, all first-of-month
SELECT COUNT(*) FROM upi_remitter_data WHERE reversal_count_mn IS NULL;   -- 16
SELECT MIN(approved_pct + bd_pct + td_pct),
       MAX(approved_pct + bd_pct + td_pct) FROM upi_remitter_data;        -- about 99.99 and 100.01
```
 

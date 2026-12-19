# UPI Payment Reliability: Which Banks Should NPCI Escalate First?
 
An analysis of twelve months of NPCI's bank-level UPI performance data (November 2025 to October 2026), using Python and PostgreSQL, with a Power BI dashboard planned.
 
**Status:** data preparation and first-round analysis are done. The bank ranking, the dashboard and the final recommendations are in progress.
 
## The business problem
 
UPI is India's main real-time payment system, run by NPCI. When a payment fails, the customer feels it immediately. Some failures are expected, such as insufficient balance or a wrong PIN. Others come from technical problems on the bank or NPCI side.
 
**Stakeholder:** the NPCI operations head, who can escalate individual banks, set performance thresholds or issue advisories.
 
**Decision this project supports:** which 3 to 5 banks to escalate first for technical reliability.
 
**Why it's not a simple ranking:** banks differ hugely in size. SBI handled about 7,160 million UPI payments in October 2026, while many banks on the list handle under 100 million. A bank with a high failure *rate* may affect few customers, and a large bank with a modest rate may affect millions. The analysis has to look at both.
 
## Data
 
- **Source:** NPCI UPI Ecosystem Statistics, Top 50 Member Performance (Remitter), downloaded as 12 monthly Excel files.
- **Size:** 600 rows (50 entries x 12 months), 9 columns after cleaning.
- **Type:** real, aggregated statistics. Not transaction-level, and not synthetic.
 
Full details, column definitions and every data quality issue are in [DATA_DOCUMENTATION.md](DATA_DOCUMENTATION.md).
 
## Approach
 
1. **Inspect and clean** the raw files in Python (pandas): text percentages, thousands separators in volumes, dashes for missing values, inconsistent bank names.
2. **Load into PostgreSQL** and cross-check results against pandas.
3. **Analyse** with SQL (weighted rates, rankings, window functions) and Python (reversal behaviour, repeat high-decline banks).
4. **Next:** one ranking that combines failure rate and failure volume, then a Power BI dashboard and recommendations.
 
## What I found so far
 
These findings are preliminary. The final ranking comes next.
 
**1. Rate and count give different answers.** In October 2026, Baroda U.P. Bank had the highest technical decline rate (2.27%), but on 121.6 million payments that is about 2.76 million declines, only 7th highest. SBI's rate was 1.09%, yet on 7,160 million payments that is about 78 million declines, the most of any bank. A rate-only list and a count-only list send an escalation team in different directions.
 
**2. Seven banks went above a 3% technical decline rate at least once** (17 bank-months in total). Baroda U.P. Bank did it in five of the nine months it appears in the Top 50, peaking at 10.17% in March 2026. Rajasthan Marudhara Gramin Bank and Telangana Grameena Bank each did it in three months. These banks are small: across the year, their average monthly volumes ranged from 0.7% to 1.6% of SBI's average monthly volume. Even Baroda U.P.'s worst month was about 9.2 million declines, roughly 12% of SBI's October estimate.
 
**3. SBI contributes the most technical declines.** It is in the top five banks by estimated technical declines in 11 of 12 months. Punjab National Bank appears in 8 months, India Post Payments Bank and Union Bank of India in 6 each. The counts add up to 60 (12 months x 5). Size drives most of this, so it measures impact and not poor performance. But 7 of the 60 slots went to small banks with high rates (Baroda U.P. 3, Rajasthan Marudhara 2, Telangana 1, NSDL Payments Bank 1), so a bad enough rate can push a small bank into the top five.
 
**4. Business declines are rising, technical declines are not.** Volume-weighted BD% rose from 8.0% (Nov 2025) to 11.0% (Oct 2026), almost every month, while weighted TD% stayed between 0.2% and 0.5% with no trend. BD is far larger than TD but includes customer-side causes, so this project focuses on TD. The data can't explain why BD is rising.
 
**5. SBI's technical decline rate moves around.** It ranged from 0.04% in February 2026 to 1.09% in October 2026. HDFC and Axis stayed low, and ICICI had occasional spikes. One year of data isn't enough to call a lasting upward trend.
 
**6. March and June 2026 reversal figures are identical.** For 47 of 48 banks, reversal count and success rate match exactly across the two months (the 48th differs only by rounding). The raw files and NPCI's website show the same values, so this is in the published data. No other pair of months matches, and TD and volume differ normally. I excluded both months from any reversal analysis.
 
**7. August 2026 reversal data looks unusual.** Five of the six rows with reversal success of exactly 0% or 100% fall in August, and August had the lowest median reversal success of the year (84.26%). Maharashtra Gramin Bank reported 0% on about 94,000 reversals. I can't tell from the data whether this is a reporting quirk or real, so I treat it with caution.
 
## Data problems I had to solve
 
| Problem | Impact if ignored | Fix |
|---|---|---|
| Volumes of 1,000 million or more were stored as text with commas | The 46 largest-bank values would have silently become blanks, losing exactly the banks that matter most | Stripped commas, then converted |
| Same bank, different capitalisation (90 spellings for 57 names) | Each bank's history split in two | Lowercased and standardised |
| Four banks renamed mid-period | Short, broken histories | Merged after checking months didn't overlap and volume continued smoothly |
| Two non-bank entities that behave unlike banks | Would drag averages toward zero declines | Kept but flagged, and excluded from rankings |
| Reversal columns copied between March and June 2026 | Reversal conclusions would rest on duplicated figures | Confirmed in raw files and on NPCI's site, excluded both months from reversal analysis |
| Dashes where reversal counts were missing | Filling with 0 would claim "no reversals" | Left as NULL |
 
I caught one of my own mistakes along the way: a conversion step turned real numbers into blanks (308 missing instead of the expected 16). I found it by comparing missing-value counts before and after, not by trusting the column type.
 
## Limitations
 
- Top 50 only, so banks drop in and out of the list.
- Monthly aggregates only, with no reason codes, so I can say *where* failures concentrate but not *why*.
- Twelve months, which is too short for seasonality or long-term trends.
- Bank renames are inferred from the data, not confirmed externally.
- Data is by bank, not by UPI app.
- Reversal columns are unreliable for March, June and August 2026.
 
## Files
 
| File | What it does |
|---|---|
| `01_getting_familiar_with_data.ipynb` | Inspects one NPCI file, converts text percentages, investigates blanks and non-bank entities |
| `02_data_loading_and_cleaning.ipynb` | Loads all 12 files, fixes volume and reversal columns, standardises names, builds the clean table |
| `03_reversal_and_decline_analysis.ipynb` | Reversal extremes, the August 2026 check, repeat high-decline banks |
| `03_analysis_queries.sql` | Monthly weighted rates, rate vs count rankings, large-bank comparison, top-five by estimated failures |
| `DATA_DOCUMENTATION.md` | Data source, dictionary, quality log and limitations |
| `WORKLOG.md` | Day-by-day log of decisions, mistakes and lessons |
 
## How to reproduce
 
1. Download the 12 monthly *Top 50 Member Performance, Remitter* files from the [NPCI ecosystem statistics page](https://www.npci.org.in/product/ecosystem-statistics/upi). Keep each file's name consistent so notebook 02 can read the month from it (see the loader in that notebook).
2. Install the requirements: `pip install pandas numpy openpyxl`.
3. Run notebook 01, then notebook 02. This writes `data/processed/upi_remitter_clean.csv`. Set the folder paths at the top of each notebook for your machine.
4. Create the table and import the CSV (see section 10 of `DATA_DOCUMENTATION.md`), then run `03_analysis_queries.sql`.
5. Run notebook 03. Load the CSV with `pd.read_csv(path, parse_dates=["month"])`.
 
## Tools
 
Python (pandas, NumPy), PostgreSQL, Jupyter. Power BI is planned for the dashboard.
 
## What's next
 
- One bank ranking that combines failure rate and failure volume
- Business-decline analysis, since BD is a much larger source of failed payments than TD
- Power BI dashboard
- Final recommendations for the NPCI operations head
 
## Data source and credit
 
All figures come from NPCI's UPI Ecosystem Statistics. The data belongs to NPCI. Please check NPCI's terms before republishing the raw files.
 

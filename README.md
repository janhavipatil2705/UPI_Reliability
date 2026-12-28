# UPI Payment Reliability: Which Banks Should NPCI Escalate First?
 
An analysis of twelve months of NPCI's bank-level UPI performance data (November 2025 to October 2026), using Python, PostgreSQL and Power BI, to recommend which banks the NPCI operations head should escalate first for technical reliability.
 
![Page 1: Is UPI getting more reliable?](dashboard/page1.png)
![Page 2: Who to escalate?](dashboard/page2.png)
 
## The short answer
 
Escalate these five banks first: **Central Bank of India, Baroda U.P. Bank, Rajasthan Marudhara Gramin Bank, NSDL Payments Bank and Telangana Grameena Bank.** Each combines a persistently high technical decline rate with meaningful payment volume.
 
SBI, PNB, India Post and Canara have the largest failure *counts*, but their rates are close to the market average, so their counts reflect size, not poor reliability. Ranking by count alone would send the escalation team to the wrong banks, and so would ranking by rate alone.
 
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
4. **Prioritise** banks using failure volume and failure rate relative to the market together.
5. **Visualise** the results in a two-page Power BI dashboard.
 
### Key measures
 
- **Technical decline (TD) rate:** the share of a bank's payments declined for technical reasons.
- **Estimated technical failures (millions):** `volume_mn * td_pct / 100`. An estimate, because NPCI rounds the percentage to two decimals.
- **Market TD rate:** the volume-weighted TD rate across all banks in a month.
- **Ratio:** a bank's share of failures divided by its share of volume in a month. This equals the bank's TD rate divided by the market TD rate. A ratio of 1 is average, and 3 means three times as many technical declines per payment as the market.
 
## What I found
 
**1. Rate and count give different answers.** In October 2026, Baroda U.P. Bank had the highest technical decline rate (2.27%), but on 121.6 million payments that is about 2.76 million declines, only 7th highest. SBI's rate was 1.09%, yet on 7,160 million payments that is about 78 million declines, the most of any bank. A rate-only list and a count-only list send an escalation team in different directions.
 
**2. Seven banks went above a 3% technical decline rate at least once** (17 bank-months in total). Baroda U.P. Bank did it in five of the nine months it appears in the Top 50, peaking at 10.17% in March 2026. Rajasthan Marudhara Gramin Bank and Telangana Grameena Bank each did it in three months. These banks are small: across the year, their average monthly volumes ranged from 0.7% to 1.6% of SBI's average monthly volume. Even Baroda U.P.'s worst month was about 9.2 million declines, roughly 12% of SBI's October estimate.
 
**3. SBI contributes the most technical declines.** It is in the top five banks by estimated technical declines in 11 of 12 months. Punjab National Bank appears in 8 months, India Post Payments Bank and Union Bank of India in 6 each. The counts add up to 60 (12 months x 5). Size drives most of this, so it measures impact and not poor performance. But 7 of the 60 slots went to small banks with high rates (Baroda U.P. 3, Rajasthan Marudhara 2, Telangana 1, NSDL Payments Bank 1), so a bad enough rate can push a small bank into the top five.
 
**4. Business declines are rising, technical declines are not.** Volume-weighted BD% rose from 8.0% (Nov 2025) to 11.0% (Oct 2026), almost every month, while weighted TD% stayed between 0.2% and 0.5% with no trend. BD is far larger than TD but includes customer-side causes, so this project focuses on TD. The data can't explain why BD is rising.
 
**5. Monthly technical failures swing widely, driven by SBI.** Estimated failures ranged from about 44 million (February 2026) to about 129 million (October 2026) with no steady rise, even though total volume grew by roughly 30% over the year. In October 2026, SBI alone accounted for about 61% of the estimated failures (about 78 of 129 million). SBI's own TD rate ranged from 0.04% in February 2026 to 1.09% in October 2026, while HDFC and Axis stayed low and ICICI had occasional spikes. One year of data isn't enough to call a lasting trend.
 
**6. March and June 2026 reversal figures are identical.** For 47 of 48 banks, reversal count and success rate match exactly across the two months (the 48th differs only by rounding). The raw files and NPCI's website show the same values, so this is in the published data. No other pair of months matches, and TD and volume differ normally. I excluded both months from any reversal analysis.
 
**7. August 2026 reversal data looks unusual.** Five of the six rows with reversal success of exactly 0% or 100% fall in August. Even after excluding March and June, August has the lowest median reversal success of the 10 valid months (84.26%, against 86.80% in February). 33 of 48 banks were lower in August than their own median, 16 by more than 10 points and 9 by more than 50 points (ICICI, Kotak and Bandhan were each about 90 points lower). Maharashtra Gramin Bank reported 0% on about 94,000 reversals. The data can't say whether this is a reporting quirk or real, so I don't draw bank-level reversal conclusions from it.
 
## Recommendation: who to escalate first
 
I combined two views for each bank: **impact** (estimated technical failures over the 12 months) and **persistence** (months where its technical decline rate was more than twice the market's volume-weighted rate, and months above 1%). A bank is a candidate if it was more than twice the market rate in at least half its months **and** above 1% TD in at least three months. Eleven banks passed. The five with the largest impact are the first wave:
 
| Priority | Bank | Est. technical failures (mn, 12 months) | Avg TD% | Months TD above 1% | Months above 2x market rate |
|---|---|---|---|---|---|
| 1 | Central Bank of India | 50.6 | 1.00 | 4 of 12 | 8 of 12 |
| 2 | Baroda U.P. Bank | 34.7 (9 months in data) | 4.18 | 9 of 9 | 9 of 9 |
| 3 | Rajasthan Marudhara Gramin Bank | 17.7 | 2.28 | 8 of 12 | 11 of 12 |
| 4 | NSDL Payments Bank | 14.2 | 1.59 | 7 of 12 | 8 of 12 |
| 5 | Telangana Grameena Bank | 13.3 | 2.04 | 9 of 12 | 10 of 12 |
 
**Watchlist:** Maharashtra Gramin, Punjab and Sind, Karnataka Gramin, ESAF Small Finance, Chaitanya Godavari and Sarva Haryana Gramin. They are persistent but either small in impact or only just above the thresholds.
 
**Deliberately not escalated:** SBI, PNB, India Post and Canara top the count ranking, but their rates are close to the market average (SBI's average ratio is 1.04). Their counts reflect size.
 
Notes: Baroda U.P. stays 6th by impact whether or not it is combined with Uttar Pradesh Gramin Bank, so the shortlist doesn't depend on that naming question. Central Bank's rate (about 1%) is the weakest of the five, and it makes the list on scale and persistence. Seven of the eleven candidates are regional rural banks by name, which is worth investigating but isn't an explanation. The data can't say whether a decline is caused by the bank's systems or NPCI's, so this says where to look first, not what is wrong.
 
## Dashboard
 
A two-page Power BI report (`dashboard/UPI_reliability.pbix`):
 
- **Page 1, "Is UPI getting more reliable?"** Monthly volume-weighted business and technical decline rates, monthly estimated technical failures, and headline figures for the latest month.
- **Page 2, "Who should NPCI escalate first?"** The five first-wave banks and the six watchlist banks, with a chart of failure count against average technical decline rate for all 50 banks, which shows why SBI is not on the list.
 
The report reads the three CSV files in `data/processed/`. If you open it on another machine, point Power BI at your copy of those files (Home, Transform data, Data source settings).
 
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
- Ratios are sensitive when the market rate is low, so the shortlist also requires an absolute level (TD above 1% in at least three months).
 
## Repository structure
 
```
.
├── README.md
├── DATA_DOCUMENTATION.md
├── WORKLOG.md
├── notebooks/
│   ├── 01_getting_familiar_with_data.ipynb
│   ├── 02_data_loading_and_cleaning.ipynb
│   └── 03_reversal_and_decline_analysis.ipynb
├── sql/
│   └── 03_analysis_queries.sql
├── data/
│   ├── raw/                (not included, see "How to reproduce")
│   └── processed/
│       ├── upi_remitter_clean.csv
│       ├── monthly_metrics.csv
│       └── bank_escalation_summary.csv
└── dashboard/
    ├── UPI_reliability.pbix
    ├── page1.png
    └── page2.png
```
 
| File | What it does |
|---|---|
| `01_getting_familiar_with_data.ipynb` | Inspects one NPCI file, converts text percentages, investigates blanks and non-bank entities |
| `02_data_loading_and_cleaning.ipynb` | Loads all 12 files, fixes volume and reversal columns, standardises names, builds the clean table |
| `03_reversal_and_decline_analysis.ipynb` | Reversal checks, repeat high-decline banks, escalation metric, shortlist and exports |
| `03_analysis_queries.sql` | Monthly weighted rates, rate vs count rankings, large-bank comparison, top five by estimated failures |
| `monthly_metrics.csv`, `bank_escalation_summary.csv` | Exports for the dashboard: monthly estimated failures, shares and rate ratio per bank, and the 12-month summary per bank |
| `DATA_DOCUMENTATION.md` | Data source, dictionary, quality log and limitations |
| `WORKLOG.md` | Day-by-day log of decisions, mistakes and lessons |
 
## How to reproduce
 
1. Download the 12 monthly *Top 50 Member Performance, Remitter* files from the [NPCI ecosystem statistics page](https://www.npci.org.in/product/ecosystem-statistics/upi) and save them in `data/raw/`. Keep the file names consistent so notebook 02 can read the month from each one (see the loader in that notebook). I haven't included the raw files because I haven't verified NPCI's reuse terms.
2. Install the requirements: `pip install pandas numpy openpyxl`.
3. Run notebooks 01 and 02. This writes `data/processed/upi_remitter_clean.csv`.
4. Create the table and import the CSV (see section 10 of `DATA_DOCUMENTATION.md`), then run `sql/03_analysis_queries.sql`.
5. Run notebook 03. Load the clean CSV with `pd.read_csv(path, parse_dates=["month"])`. It writes `monthly_metrics.csv` and `bank_escalation_summary.csv`.
6. Open `dashboard/UPI_reliability.pbix` and point it at the CSVs in `data/processed/`.
 
## Tools
 
Python (pandas, NumPy), PostgreSQL, Jupyter, Power BI.
 
## What I'd do next
 
- Business-decline analysis, since BD is a much larger source of failed payments than TD and it rose over the year.
- Extend the data back to earlier months to test whether the persistent banks were already persistent, and to compare the same month across years.
- Ask NPCI about the identical March and June reversal figures and the unusual August figures.
 
## Data source and credit
 
All figures come from NPCI's UPI Ecosystem Statistics. The data belongs to NPCI. Please check NPCI's terms before republishing the raw files.
 

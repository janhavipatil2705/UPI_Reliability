DAY 1
Performed a rough EDA on only one file(October 2026) to get to know about the data.
Fixed the datatypes of the columns where i stripped the % sign from the texts and converted them into float values for better analysis.. which gave birth to a new problem..
The new problem was that three values out of all fifty were turned NaN since I had used errors = "coerce" which made me question why this happened.
After finding out, I got to know that the entries that had NaN in their columns weren't actually banks but were Fintech companies.. which made me drop them.

DAY 2
After that, loaded all the files(all 12 months- from November 2025 to October 2026) but got an error because the second last files(Sept 2026 and Oct 2026) had additional columns that were not in the other ten files.
Inspected those columns and found out they were irrelevant so dropped them before finally loading all the files at once... but again.
While loading all the files together, learned a bit about new library that is known as **glob**.
After that I found out that the columns names were mismatched too so I fixed them too.

After loading all the files..

Found out that total volume and total debit reversal count is in object datatype, not int or float as it should be.. so solved that to make our analysis smoother.
How?
Created a dummy copy of original dataset as raw_df.
Converted the datatypes of the said columns to numeric only to find 46+ null/ NA values so had to fix that first, for which I investigated the columns and where it is null to discover that total volume had commas(,) in it's values, which is why it was treated as null.
How I fixed it? Changed the column's datatype to string and replaced "," with "" before changing the datatype to float
After this i moved on to total debit reversal to find the problem here was that the data was null

Another problem spotted: bank names differ between files
The names appear as State Bank Of India, Hdfc Bank Ltd. and Bank Of Baroda, while the other months use State Bank of India, HDFC Bank Ltd. and Bank of Baroda. Python treats these as different banks, so SBI's history would split in two.

DAY 3
About the problem mentioned above, I made a new column and stripped the extra spaces and converted the names of the banks into lowercase.
The output? The unique bank names went from 90 to 57 🫨🫨
Then I created a new column is_bank that stores true or false values for the entries that are fintech companies and not banks 
After this comes the part where i struggled the most.. standardizing the names of columns that were repeated like Karnataka bank and Karnataka bank ltd. etc

did that by making a pivot table with columns values as such banks with same names, rows having the months and values as  total values

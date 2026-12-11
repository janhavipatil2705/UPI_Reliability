Performed a rough EDA on only one file(October 2026) to get to know about the data
Fixed the datatypes of the columns where i stripped the % sign from the texts and converted them into float values for better analysis.. which gave birth to a new problem..
The new problem was that three values out of all fifty were turned NaN since I had used errors = "coerce" which made me question why this happened
After finding out, I got to know that the entries that had NaN in their columns weren't actually banks but were Fintech companies.. which made me drop them


After that, loaded all the files(all 12 months- from November 2025 to October 2026) but got an error because the second last files(Sept 2026 and Oct 2026) had additional columns that were not in the other ten files.
Inspected those columns and found out they were irrelevant so dropped them before finally loading all the files at once... but again
While loading all the files together, learned a bit about new library that is known as **glob**
After that I found out that the columns names were mismatched too so I fixed them too


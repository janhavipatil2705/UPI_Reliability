-- post-import data validation
-- Total records
select count(*) from upi_remitter_data;

-- Records per month
select month, count(*) from upi_remitter_data group by month;

-- Missing reversal counts
select count(*) as missing_reversals from upi_remitter_data where reversal_count_mn is null;

-- Percentage sum (Approved + BD + TD)
with totals as(
select bank, approved_pct + bd_pct + td_pct as total_pct from upi_remitter_data
)
select max(total_pct) as maximum_percentage_sum, min(total_pct) as minimum_percentage_sum from totals;



-- --------------XX--------------
-- BUSINESS ANALYSIS QUERIES
-- --------------XX--------------

-- 1. How are the overall technical decline (TD) and business decline (BD) rates changing month by month?
select
    month,
    sum(volume_mn * bd_pct) / sum(volume_mn) as weighted_bd_pct,
    sum(volume_mn * td_pct) / sum(volume_mn) as weighted_td_pct
from upi_remitter_data
where is_bank = TRUE
group by month
order by month asc;

-- ConCLUSIon_1:
-- The monthly volume-weighted analysis shows that business decline rates increased from approximately 8.04% in November 2025 to 11.03% in October 2026, indicating a broadly rising trend over the analysis period. Technical decline rates remained substantially lower, fluctuating between approximately 0.20% and 0.47%. Although TD% experienced fluctuations, October 2026 recorded the highest technical decline rate in the period. These findings suggest that business declines account for a larger proportion of declined transactions than technical declines. However, the increase in technical decline rates towards October warrants further monitoring.

-- 2. Which banks had the highest technical decline percentages in October 2026?
select
    bank,
    volume_mn,
    td_pct
from upi_remitter_data
where month = '2026-10-01'
  and is_bank = TRUE
order by td_pct desc
limit 10;


-- 3. Which banks contributed the largest estimated number of technically declined transactions in October 2026?
select
    bank,
    volume_mn,
    td_pct,
    (volume_mn * td_pct) / 100 as estimated_technical_failures_mn
from upi_remitter_data
where month = '2026-10-01'
  and is_bank = TRUE
order by estimated_technical_failures_mn desc
limit 10;


-- ConCLUSIon_2:
-- The two rankings differ because TD% measures the proportion of transactions declined, whereas estimated technical failures measure the actual scale of impact, taking transaction volume into account. For example, Baroda U.P. Bank has the highest TD% (2.27%) but ranks seventh in estimated technical failures (approximately 2.76 million), while State Bank of India has a lower TD% (1.09%) but ranks first with approximately 78.05 million estimated technical failures because of its much higher transaction volume.

-- --------------XX--------------
-- CHECKING THE EXTREMES
-- --------------XX--------------

-- 4. Which banks have reversal_success_pct of exactly 0% or 100%, and what are their transaction volumes?
select
    bank,
    volume_mn,
    month,
    reversal_success_pct
from upi_remitter_data
where (reversal_success_pct = 0 OR reversal_success_pct = 100)
  and is_bank = TRUE
order by reversal_success_pct asC;


-- 5. Which banks have td_pct above 3% in any month? Show bank, month, volume and TD%.
select
    bank,
    month,
    volume_mn,
    td_pct
from upi_remitter_data
where td_pct > 3
  and is_bank = TRUE
order by td_pct desc;

-- 6. Are large banks such as SBI, HDFC, ICICI and Axis experiencing similar technical decline trends, or is SBI showing a different pattern?
select 
	bank, 
	month, 
	td_pct, 
	volume_mn 
from upi_remitter_data
where bank in ('state bank of india', 'hdfc bank ltd.', 'axis bank ltd.', 'icici bank ltd.') and is_bank = True
order by month asc, bank asc;

-- ConCLUSIon_3:
-- The monthly comparison of SBI, HDFC, ICICI and Axis Bank indicates that SBI experienced comparatively higher technical decline rates during several months of the analysis period. Its TD rate fluctuated considerably, declining to 0.04% in February 2026 before reaching 1.09% in October 2026. HDFC and Axis maintained relatively low and stable technical decline rates, while ICICI showed occasional spikes, particularly in January and September 2026. SBI's October 2026 TD rate was notably higher than the other three banks, suggesting that its technical decline performance warrants further investigation. However, the fluctuations across the period mean that a persistent upward trend cannot yet be established.

-- 7. Which banks repeatedly appear among the five banks with the highest estimated technical failures, and therefore may have a consistently high transaction impact?
with monthly_failures as (
    select
        bank,
        month,
        volume_mn,
        (volume_mn * td_pct) / 100 as est_failures,
        row_number() over (
            partition by month
            order by (volume_mn * td_pct) / 100 desc
        ) as rn
    from upi_remitter_data
    where is_bank = TRUE
)
select
    bank,
    count(*) as months_in_top_5
from monthly_failures
where rn <= 5
group by bank
order by months_in_top_5 desc;

-- ConCLUSIon_4:
-- The monthly top-five analysis identified State Bank of India as the most consistently high-impact bank, appearing among the top five banks by estimated technical failures in 11 of the 12 months. Punjab National Bank followed with 8 appearances, while India Post Payments Bank and Union Bank of India appeared in 6 months each. These results indicate that large transaction-volume banks repeatedly contribute substantial estimated technical failure volumes. However, this ranking reflects transaction impact rather than technical decline rate. Therefore, it should be considered alongside the repeat-offender analysis based on TD%. SBI, PNB, India Post Payments Bank and Union Bank of India warrant further investigation from a transaction-impact perspective.

with march_data as(
	select *
	from upi_remitter_data
	where month = '01-03-2026'
),
june_data as(
	select *
	from upi_remitter_data
	where month = '01-06-2026'
)
select 
	march_data.bank,
	march_data.reversal_count_mn as march_reversal_count_mn,
	june_data.reversal_count_mn as june_reversal_count_mn,
	march_data.reversal_success_pct as march_reversal_success_pct,
	june_data.reversal_success_pct as june_reversal_success_pct
from 
	march_data
join 
	june_data
on
	march_data.bank = june_data.bank
where 
	march_data.reversal_count_mn = june_data.reversal_count_mn 
and march_data.reversal_success_pct = june_data.reversal_success_pct
and march_data.is_bank = True
and june_data.is_bank = True



with march_data as(
	select *
	from upi_remitter_data
	where month = '01-03-2026'
),
june_data as(
	select *
	from upi_remitter_data
	where month = '01-06-2026'
)
selectConT
    count(*) as banks_compared,
    count(*) filter (
        where march_data.reversal_count_mn = june_data.reversal_count_mn
          and march_data.reversal_success_pct = june_data.reversal_success_pct
    ) as both_reversal_fields_match,
    count(*) filter (
        where march_data.td_pct = june_data.td_pct
    ) as td_matches
from march_data
join june_data
    on march_data.bank = june_data.bank;




select
    a.month as first_month,
    b.month as second_month,
    count(*) as banks_compared,
    count(*) filter (
        where a.reversal_count_mn = b.reversal_count_mn
          and a.reversal_success_pct = b.reversal_success_pct
    ) as both_reversal_fields_match,
    count(*) filter (
        where a.td_pct = b.td_pct
    ) as td_matches
from upi_remitter_data a
join upi_remitter_data b
    on a.bank = b.bank
    and b.month = (a.month + INTERVAL '1 month')::date
where a.is_bank = TRUE
  and b.is_bank = TRUE
GROUP BY a.month, b.month
ORDER BY a.month;

-- CONCLUSION: The March and June 2026 reversal count and reversal success percentage figures are identical for 47 of the 48 banks present in both months. This duplication was verified in the original saved Excel files and in fresh downloads from NPCI's website. Therefore, the issue is present in the published source data. The correct month cannot be determined from the available data, so both months' reversal figures have been excluded from bank-level conclusions.













SELECT
    m.bank,
    m.reversal_count_mn AS march_count,
    j.reversal_count_mn AS june_count,
    m.reversal_success_pct AS march_success_pct,
    j.reversal_success_pct AS june_success_pct
FROM upi_remitter_data m
JOIN upi_remitter_data j
    ON m.bank = j.bank
WHERE m.month = '2026-03-01'
  AND j.month = '2026-06-01'
  AND m.is_bank = TRUE
  AND j.is_bank = TRUE
  AND (
      m.reversal_count_mn IS DISTINCT FROM j.reversal_count_mn
      OR
      m.reversal_success_pct IS DISTINCT FROM j.reversal_success_pct
  );














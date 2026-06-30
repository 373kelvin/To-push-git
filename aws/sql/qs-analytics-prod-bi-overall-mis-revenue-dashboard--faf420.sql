-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-overall_mis_revenue_dashboard
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-overall_mis_revenue_dashboard
-- fetched_at: 2026-06-30 04:23:21
--
truncate table analytics_team.overall_mis_revenue_dashboard;
insert  into analytics_team.overall_mis_revenue_dashboard(
with revenue_cte as(
select distinct 
       (case when a.months >= '2025-07' and a.months <= '2025-09' then 'last_2q' 
             when a.months >= '2025-10' and a.months <= '2025-12' then 'last_q' end) as period_q,
       (case when a.months = '2025-11' then 'last_2m'
             when a.months = '2025-12' then 'last_m'
             when a.months = '2026-01' then 'current_m' end) as period_m, 
       a.dates, eq_bkg, fo_bkg, total_bkg, interest 
from
(select to_char(order_date, 'yyyy-mm') as months,
       date(order_date) as dates,
       sum(eq_brokerage) as eq_bkg,
       sum(fno_brokerage) as fo_bkg,
       sum(brokerage) as total_bkg
from analytics_team.user_wise_brokerage_daily
where to_char(order_date, 'yyyy-mm') >= '2025-07'
group by 1,2) a

left join

(select to_char(dpc_date, 'yyyy-mm') as months,
       date(dpc_date) as dates,
       sum(interest_charges) as interest
from dbo.staging_accrual_charges_mtf_history
where to_char(dpc_date, 'yyyy-mm') >= '2025-07'
group by 1,2) b on a.months = b.months and a.dates = b.dates),

charges_cte as(
select to_char(voucher_date, 'yyyy-mm') as months,
date(voucher_date) as dates,
(case when months >= '2025-07' and months <= '2025-09' then 'last_2q' 
             when months >= '2025-10' and months <= '2025-12' then 'last_q' end) as period_q,
(case when months = '2025-11' then 'last_2m'
             when months = '2025-12' then 'last_m'
             when months = '2026-01' then 'current_m' end) as period_m, 
SUM(case when jv_type in ('EXTERNALDP','INTERNALDP') then amount else 0 end) as depository_charges,
SUM(case when jv_type = 'PG' then amount else 0 end) as pg_charges,
SUM(case when jv_type = 'AUTOSQOFF' then amount else 0 end) as autosqoff_charges,
SUM(case when jv_type = 'DPC' then amount else 0 end) as delayed_payment_charges
from dbo.vw_cls_client_ledger 
where voucher_type='Journal Voucher'
  and date(voucher_date) >= '2025-07-01'
group by 1,2,3),

ipo_revenue_cte as
(select 
to_char(created_at, 'yyyy-mm') as months, 
created_at as dates,
(case when months >= '2025-07' and months <= '2025-09' then 'last_2q' 
             when months >= '2025-10' and months <= '2025-12' then 'last_q' end) as period_q,
(case when months = '2025-11' then 'last_2m'
             when months = '2025-12' then 'last_m'
             when months = '2026-01' then 'current_m' end) as period_m, 
count(distinct application_id)*30 as ipo_payment_revenue,
sum(case when application_status='ALLOTMENT_SUCCESSFUL' 
           then (allotment_quantity*allotment_price*0.35)/100 
         else 0 end)::float as ipo_allocation_revenue,
ipo_payment_revenue + ipo_allocation_revenue as ipo_revenue
from
(select application_id,application_status,
        allotment_quantity,allotment_price,
        date(created_at) as created_at
from ipo_data.ipo_application
where application_status in ('PAYMENT_SUCCESS',
                             'ALLOTMENT_SUCCESSFUL',
                             'ALLOTMENT_FAILED'))
group by 1, 2)

-- select * into overall_mis_revenue_dashboard from

(select
1 as "sno",
'Equity Brokerage' as "parameter",
'Crores' as "unit",
sum(case when period_q = 'last_2q' then eq_bkg end)::float/10000000 as last_2q,
sum(case when period_q = 'last_q' then eq_bkg end)::float/10000000 as last_q,
sum(case when period_m = 'last_2m' then eq_bkg end)::float/10000000 as last_2m,
sum(case when period_m = 'last_m' then eq_bkg end)::float/10000000 as last_m,
sum(case when dates between '2025-12-01'::date and (current_date - interval '1 month') then eq_bkg end)::float/10000000 as lmtd,
sum(case when period_m = 'current_m' then eq_bkg end)::float/10000000 as current_m
from revenue_cte
)

union all

(select
2 as "sno",
'F&O Brokerage' as "parameter",
'Crores' as "unit",
sum(case when period_q = 'last_2q' then fo_bkg end)::float/10000000 as last_2q,
sum(case when period_q = 'last_q' then fo_bkg end)::float/10000000 as last_q,
sum(case when period_m = 'last_2m' then fo_bkg end)::float/10000000 as last_2m,
sum(case when period_m = 'last_m' then fo_bkg end)::float/10000000 as last_m,
sum(case when dates between '2025-12-01'::date and (current_date - interval '1 month') then fo_bkg end)::float/10000000 as lmtd,
sum(case when period_m = 'current_m' then fo_bkg end)::float/10000000 as current_m
from revenue_cte
)

union all

(select
3 as "sno",
'Total Brokerage' as "parameter",
'Crores' as "unit",
sum(case when period_q = 'last_2q' then total_bkg end)::float/10000000 as last_2q,
sum(case when period_q = 'last_q' then total_bkg end)::float/10000000 as last_q,
sum(case when period_m = 'last_2m' then total_bkg end)::float/10000000 as last_2m,
sum(case when period_m = 'last_m' then total_bkg end)::float/10000000 as last_m,
sum(case when dates between '2025-12-01'::date and (current_date - interval '1 month') then total_bkg end)::float/10000000 as lmtd,
sum(case when period_m = 'current_m' then total_bkg end)::float/10000000 as current_m
from revenue_cte
)

union all

(select 4 as sno,
'Float' as "parameter",
'Crores' as "unit",
last_2q::float/10000000, last_q::float/10000000, 
last_2m::float/10000000, last_m::float/10000000, 
lmtd::float/10000000, current_m::float/10000000
from
((select sum(vdt_running_bal) as last_2q from
(select vdt, vdt_running_bal, row_number() over(partition by ucc order by vdt desc, sno desc) as rnk 
from dbo.ledger_staging_new
where vdt <= '2025-09-30')
where rnk = 1)

left join

(select sum(vdt_running_bal) as last_q from
(select vdt, vdt_running_bal, row_number() over(partition by ucc order by vdt desc, sno desc) as rnk 
from dbo.ledger_staging_new
where vdt <= '2025-12-31')
where rnk = 1) on 1=1

left join

(select sum(vdt_running_bal) as last_2m from
(select vdt, vdt_running_bal, row_number() over(partition by ucc order by vdt desc, sno desc) as rnk 
from dbo.ledger_staging_new
where vdt <= '2025-11-30')
where rnk = 1) on 1=1

left join

(select sum(vdt_running_bal) as last_m from
(select vdt, vdt_running_bal, row_number() over(partition by ucc order by vdt desc, sno desc) as rnk 
from dbo.ledger_staging_new
where vdt <= '2025-12-31')
where rnk = 1) on 1=1

left join

(select sum(vdt_running_bal) as lmtd from
(select vdt, vdt_running_bal, row_number() over(partition by ucc order by vdt desc, sno desc) as rnk 
from dbo.ledger_staging_new
where date(vdt) <= (current_date - interval '1 month'))
where rnk = 1) on 1=1

left join

(select sum(vdt_running_bal) as current_m from
(select vdt, vdt_running_bal, row_number() over(partition by ucc order by vdt desc, sno desc) as rnk 
from dbo.ledger_staging_new
where vdt <= '2026-01-30')
where rnk = 1) on 1=1)
)

union all

(select
5 as "sno",
'Depository Charges' as "parameter",
'Crores' as "unit",
sum(case when period_q = 'last_2q' then depository_charges end)::float/10000000 as last_2q,
sum(case when period_q = 'last_q' then depository_charges end)::float/10000000 as last_q,
sum(case when period_m = 'last_2m' then depository_charges end)::float/10000000 as last_2m,
sum(case when period_m = 'last_m' then depository_charges end)::float/10000000 as last_m,
sum(case when dates between '2025-12-01'::date and (current_date - interval '1 month') then depository_charges end)::float/10000000 as lmtd,
sum(case when period_m = 'current_m' then depository_charges end)::float/10000000 as current_m
from charges_cte
)

union all

(select
6 as "sno",
'PG Charges' as "parameter",
'Thousands' as "unit",
sum(case when period_q = 'last_2q' then pg_charges end)::float/1000 as last_2q,
sum(case when period_q = 'last_q' then pg_charges end)::float/1000 as last_q,
sum(case when period_m = 'last_2m' then pg_charges end)::float/1000 as last_2m,
sum(case when period_m = 'last_m' then pg_charges end)::float/1000 as last_m,
sum(case when dates between '2025-12-01'::date and (current_date - interval '1 month') then pg_charges end)::float/10000000 as lmtd,
sum(case when period_m = 'current_m' then pg_charges end)::float/1000 as current_m
from charges_cte
)

union all

(select
7 as "sno",
'Auto-Squareoff Charges' as "parameter",
'Lakhs' as "unit",
sum(case when period_q = 'last_2q' then autosqoff_charges end)::float/100000 as last_2q,
sum(case when period_q = 'last_q' then autosqoff_charges end)::float/100000 as last_q,
sum(case when period_m = 'last_2m' then autosqoff_charges end)::float/100000 as last_2m,
sum(case when period_m = 'last_m' then autosqoff_charges end)::float/100000 as last_m,
sum(case when dates between '2025-12-01'::date and (current_date - interval '1 month') then autosqoff_charges end)::float/10000000 as lmtd,
sum(case when period_m = 'current_m' then autosqoff_charges end)::float/100000 as current_m
from charges_cte
)

union all

(select
8 as "sno",
'Delayed Payment Charges' as "parameter",
'Lakhs' as "unit",
sum(case when period_q = 'last_2q' then delayed_payment_charges end)::float/100000 as last_2q,
sum(case when period_q = 'last_q' then delayed_payment_charges end)::float/100000 as last_q,
sum(case when period_m = 'last_2m' then delayed_payment_charges end)::float/100000 as last_2m,
sum(case when period_m = 'last_m' then delayed_payment_charges end)::float/100000 as last_m,
sum(case when dates between '2025-12-01'::date and (current_date - interval '1 month') then delayed_payment_charges end)::float/10000000 as lmtd,
sum(case when period_m = 'current_m' then delayed_payment_charges end)::float/100000 as current_m
from charges_cte
)

union all

(select
9 as "sno",
'IPO Revenue' as "parameter",
'Lakhs' as "unit",
sum(case when period_q = 'last_2q' then ipo_revenue end)::float/100000 as last_2q,
sum(case when period_q = 'last_q' then ipo_revenue end)::float/100000 as last_q,
sum(case when period_m = 'last_2m' then ipo_revenue end)::float/100000 as last_2m,
sum(case when period_m = 'last_m' then ipo_revenue end)::float/100000 as last_m,
sum(case when dates between '2025-12-01'::date and (current_date - interval '1 month') then ipo_revenue end)::float/10000000 as lmtd,
sum(case when period_m = 'current_m' then ipo_revenue end)::float/100000 as current_m
from ipo_revenue_cte
)
order by sno)

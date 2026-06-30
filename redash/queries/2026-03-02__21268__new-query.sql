-- Redash query export
-- id: 21268
-- name: New Query
-- created_at: 2026-03-02T09:17:32.788Z
-- updated_at: 2026-03-02T09:45:57.027Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 115
create or replace view analytics_team.mis_data_prep as
(with
sep_cte as
(select a.months, trade_days, calendar_days from
(select to_char(date(dates), 'yyyy-mm') as months, 
       count(distinct dates) as trade_days
from
(select distinct date(good_till_days_date) as dates
from eq_summary.order_summary
where traded_qty > 0 and to_char(dates, 'yyyy-mm') = '2026-03')
group by 1) a

left join

(select to_char(date(opt_in_date), 'yyyy-mm') as months, 
 count(distinct date(opt_in_date)) as calendar_days
from analytics_team.user_wise_onboarding
where to_char(date(opt_in_date), 'yyyy-mm') = '2026-03'
group by 1) b on a.months = b.months),


iru_cte as
(select distinct user_id, min(to_char(date(readiness_date), 'YYYY-MM')) as ir_month 
from mf_paytmmoney.ir_users
where financial_product = 'EQUITY' and sub_product = 'CASH'
group by 1
having ir_month >= '2025-07'),

user_trades_cte as
(select a.user_id, ft_month, traded_month, orders from
(select distinct client_id as user_id, to_char(date(good_till_days_date), 'YYYY-MM') as traded_month,
 count(distinct order_no) as orders
 from eq_summary.order_summary 
 where date(good_till_days_date) >= '2025-07-01' and traded_qty > 0
 group by 1,2) a
 
 left join
 
(select distinct user_id, to_char(date(first_trade_date), 'YYYY-MM') as ft_month
from analytics_team.user_wise_onboarding) b on a.user_id = b.user_id),

mf_new_users_cte as
(
    SELECT  
        pm_user_id AS user_id,
        to_char(MIN(DATE(transaction_date)), 'yyyy-mm') AS mf_ft_month
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_type = 'PURCHASE'
      AND pm_payment_status = 'PAYMENTDONE'
    GROUP BY pm_user_id
),

mf_sip_orders_cte as
(
select a.months, new_sips, (new_sips - deleted_sips) as net_sips
from
(select 
to_char(transaction_date,'yyyy-mm') as months,
count(distinct case when pm_investment_type='SIP' and bse_sip_date is null then pm_transaction_id end) as new_sips
from mf_transaction.mf_transaction 
where pm_payment_status in ('PAYMENTDONE')
and pm_transaction_status in ('SUCCESS','UPLOADED') 
and transaction_date >= '2025-07-01'
group by 1) a

left join
(select
to_char(updated_at,'YYYY-MM') as months,
count(id) as deleted_sips
from mf_transaction.mf_user_sip
where status = 'DELETED' and
months >= '2025-07'
group by 1) b on a.months = b.months
),

mtf_cte as(
with cte_net_value AS (
    SELECT
        sauda_date,
        COUNT(DISTINCT user_id) AS users,
        SUM(total_net_value)::float/10000000 as total_net_value_in_cr
    FROM (
        SELECT
            nPT_client_id::VARCHAR AS user_id,
            DATE(npt_archived_date) AS sauda_date,
            SUM(nPT_NET_val * -1) AS total_net_value
        FROM eq_mo_oms.net_position_table_archive
        WHERE
            nPT_NET_QTY > 0
            AND nPT_Prod_id = 'F'
        GROUP BY 1, 2
    )
    GROUP BY 1
),
cte_funded_amount AS (
    SELECT
        sauda_date,
        SUM(mtfledbal) AS funded_amount,
        SUM(mtfledbal)::float/10000000 AS funded_amount_in_cr
    FROM (
        SELECT
            DATE(sauda_date) AS sauda_date,
            mtfledbal,
            ROW_NUMBER() OVER (PARTITION BY party_code, sauda_date ORDER BY sno DESC) AS rnk
        FROM dbo.tbl_mtf_data
    ) a
    WHERE rnk = 1
    GROUP BY 1
)

SELECT
    sauda_date,
    funded_amount_in_cr,
    total_net_value_in_cr
FROM (
    SELECT
        a.sauda_date,
        b.funded_amount_in_cr,
        a.total_net_value_in_cr,
        ROW_NUMBER() OVER (PARTITION BY TO_CHAR(a.sauda_date, 'YYYY-MM') ORDER BY a.sauda_date DESC) AS rnk
    FROM cte_net_value a
    LEFT JOIN cte_funded_amount b
        ON a.sauda_date = b.sauda_date
)
WHERE rnk = 1),

revenue_cte as(
select a.*, interest from
(select to_char(order_date, 'yyyy-mm') as months,
       sum(brokerage) as bkg
from analytics_team.user_wise_brokerage_daily
where to_char(order_date, 'yyyy-mm') >= '2025-07'
group by 1) a

left join

(select to_char(dpc_date, 'yyyy-mm') as months,
       sum(interest_charges) as interest
from dbo.staging_accrual_charges_mtf_history
where to_char(dpc_date, 'yyyy-mm') >= '2025-07'
group by 1) b on a.months = b.months

)

select * from
(select
1 as "sno",
'Investment Ready' as "parameter",
'lacs' as "unit",
count(case when ir_month >= '2025-07' and ir_month <= '2025-09' then user_id end)::float/100000 as last_2q,
count(case when ir_month >= '2025-10' and ir_month <= '2025-12' then user_id end)::float/100000 as last_q,
count(case when ir_month  = '2026-01' then user_id end)::float/100000 as last_2m,
count(case when ir_month  = '2026-02' then user_id end)::float/100000 as last_m,
last_m/28*100000 as last_m_run_rate,
(last_2m + last_m)/59*100000 as last2m_lastm_run_rate,
count(case when ir_month  = '2026-03' then user_id end)::float/100000 as current_m,
current_m/(select calendar_days from sep_cte where months = '2026-03')*100000 as current_m_run_rate, 
2.00 as current_m_aop,
2.00/31*100000 as current_m_aop_run_rate,
current_m_run_rate/current_m_aop_run_rate as current_m_aop_ach
from iru_cte)

union all

(select
2 as "sno",
'Equity Traded: FT Users' as "parameter",
'lacs' as "unit",
count(distinct case when traded_month >= '2025-07' and traded_month <= '2025-09' 
                         and ft_month >= '2025-07' and     ft_month <= '2025-09'
      then user_id end)::float/100000 as last_2q,
count(distinct case when traded_month >= '2025-10' and traded_month <= '2025-12' 
                         and ft_month >= '2025-10' and     ft_month <= '2025-12'
      then user_id end)::float/100000 as last_q,
count(distinct case when traded_month = '2026-01' and ft_month = '2026-01'
      then user_id end)::float/100000 as last_2m,
count(distinct case when traded_month = '2026-02' and ft_month = '2026-02' then user_id end)::float/100000 as last_m,
last_m/20*100000 as last_m_run_rate,
(last_2m + last_m)/41*100000 as last2m_lastm_run_rate,
count(distinct case when traded_month = '2026-03' and ft_month = '2026-03' then user_id end)::float/100000 as current_m,
current_m/(select trade_days from sep_cte where months = '2026-03')*100000 as current_m_run_rate,
0.70 as current_m_aop,
0.70/20*100000 as current_m_aop_run_rate,
current_m_run_rate/current_m_aop_run_rate as current_m_aop_ach
from user_trades_cte
)

union all

(select
3 as "sno",
'Equity Traded: Ex-FT Users' as "parameter",
'lacs' as "unit",
count(distinct case when traded_month >= '2025-07' and traded_month <= '2025-09' 
                         and ft_month < '2025-07'
      then user_id end)::float/100000 as last_2q,
count(distinct case when traded_month >= '2025-10' and traded_month <= '2025-12' 
                         and ft_month < '2025-10'
      then user_id end)::float/100000 as last_q,
count(distinct case when traded_month = '2026-01' and ft_month < '2026-01'
      then user_id end)::float/100000 as last_2m,
count(distinct case when traded_month = '2026-02' and ft_month < '2026-02' then user_id end)::float/100000 as last_m,
last_m/20*100000 as last_m_run_rate,
(last_2m + last_m)/41*100000 as last2m_lastm_run_rate,
count(distinct case when traded_month = '2026-03' and ft_month < '2026-03' then user_id end)::float/100000 as current_m,
current_m/(select trade_days from sep_cte where months = '2026-03')*100000 as current_m_run_rate,
2.71 as current_m_aop,
2.71/20*100000 as current_m_aop_run_rate,
current_m_run_rate/current_m_aop_run_rate as current_m_aop_ach
from user_trades_cte
)


union all

(select
4 as "sno",
'Equity Traded MTU' as "parameter",
'lacs' as "unit",
count(distinct case when traded_month >= '2025-07' and traded_month <= '2025-09'
      then user_id end)::float/100000 as last_2q,
count(distinct case when traded_month >= '2025-10' and traded_month <= '2025-12'
      then user_id end)::float/100000 as last_q,
count(distinct case when traded_month = '2026-01'
      then user_id end)::float/100000 as last_2m,
count(distinct case when traded_month = '2026-02' 
      then user_id end)::float/100000 as last_m,
last_m/20*100000 as last_m_run_rate,
(last_2m + last_m)/41*100000 as last2m_lastm_run_rate,
count(distinct case when traded_month = '2026-03' then user_id end)::float/100000 as current_m,
current_m/(select trade_days from sep_cte where months = '2026-03')*100000 as current_m_run_rate,
3.41 as current_m_aop,
3.41/20*100000 as current_m_aop_run_rate,
current_m_run_rate/current_m_aop_run_rate as current_m_aop_ach
from user_trades_cte
)


union all

(select
5 as "sno",
'Total Orders' as "parameter",
'lacs' as "unit",
sum(case when traded_month >= '2025-07' and traded_month <= '2025-09' then orders end)::float/100000 as last_2q,
sum(case when traded_month >= '2025-10' and traded_month <= '2025-12' then orders end)::float/100000 as last_q,
sum(case when traded_month = '2026-01' then orders end)::float/100000 as last_2m,
sum(case when traded_month = '2026-02' then orders end)::float/100000 as last_m,
last_m/20*100000 as last_m_run_rate,
(last_2m + last_m)/41*100000 as last2m_lastm_run_rate,
sum(case when traded_month = '2026-03' then orders end)::float/100000 as current_m,
current_m/(select trade_days from sep_cte where months = '2026-03')*100000 as current_m_run_rate,
85.00 as current_m_aop,
85.00/20*100000 as current_m_aop_run_rate,
current_m_run_rate/current_m_aop_run_rate as current_m_aop_ach
from user_trades_cte
)

union all
(
select 6 as sno,
'MF New User - First Time' as "parameter",
'lacs' as "unit",
count(case when mf_ft_month >= '2025-07' and mf_ft_month <= '2025-09' then user_id end)::float/100000 as last_2q,
count(case when mf_ft_month >= '2025-10' and mf_ft_month <= '2025-12' then user_id end)::float/100000 as last_q,
count(case when mf_ft_month = '2026-01' then user_id end)::float/100000 as last_2m,
count(case when mf_ft_month = '2026-02' then user_id end)::float/100000 as last_m,
last_m/28*100000 as last_m_run_rate,
(last_2m + last_m)/59*100000 as last2m_lastm_run_rate,
count(case when mf_ft_month = '2026-03' then user_id end)::float/100000 as current_m,
current_m/(select calendar_days from sep_cte where months = '2026-03')*100000 as current_m_run_rate,
2.59 as current_m_aop,
2.59/28*100000 as current_m_aop_run_rate,
current_m_run_rate/current_m_aop_run_rate as current_m_aop_ach
from mf_new_users_cte
)

union all
(
select 7 as sno,
'MF New User - Cross Sell' as "parameter",
'lacs' as "unit",
count(case when ft_month >= '2025-07' and ft_month <= '2025-09' then user_id end)::float/100000 as last_2q,
count(case when ft_month >= '2025-10' and ft_month <= '2025-12' then user_id end)::float/100000 as last_q,
count(case when ft_month = '2026-01' then user_id end)::float/100000 as last_2m,
count(case when ft_month = '2026-02' then user_id end)::float/100000 as last_m,
last_m/28*100000 as last_m_run_rate,
(last_2m + last_m)/61*100000 as last2m_lastm_run_rate,
count(case when ft_month = '2026-03' then user_id end)::float/100000 as current_m,
current_m/(select calendar_days from sep_cte where months = '2026-03')*100000 as current_m_run_rate,
null::float as current_m_aop,
null::float as current_m_aop_run_rate,
null::float as current_m_aop_ach
from 
(select a.user_id, ft_month from
(select user_id, mf_ft_month from mf_new_users_cte) a
join
(select user_id, ft_month from user_trades_cte) b on a.user_id = b.user_id
where mf_ft_month < ft_month
))

union all
(
select 8 as sno,
'MF New SIP' as "parameter",
'lacs' as "unit",
sum(case when months >= '2025-07' and months <= '2025-09' then new_sips end)::float/100000 as last_2q,
sum(case when months >= '2025-10' and months <= '2025-12' then new_sips end)::float/100000 as last_q,
sum(case when months = '2026-01' then new_sips end)::float/100000 as last_2m,
sum(case when months = '2026-02' then new_sips end)::float/100000 as last_m,
last_m/28*100000 as last_m_run_rate,
(last_2m + last_m)/59*100000 as last2m_lastm_run_rate,
sum(case when months = '2026-03' then new_sips end)::float/100000 as current_m,
current_m/(select calendar_days from sep_cte where months = '2026-03')*100000 as current_m_run_rate,
null::float as current_m_aop,
null::float as current_m_aop_run_rate,
null::float as current_m_aop_ach
from mf_sip_orders_cte
)

union all
(
select 9 as sno,
'MF Net SIP' as "parameter",
'lacs' as "unit",
sum(case when months >= '2025-07' and months <= '2025-09' then net_sips end)::float/100000 as last_2q,
sum(case when months >= '2025-10' and months <= '2025-12' then net_sips end)::float/100000 as last_q,
sum(case when months = '2026-01' then net_sips end)::float/100000 as last_2m,
sum(case when months = '2026-02' then net_sips end)::float/100000 as last_m,
last_m/28*100000 as last_m_run_rate,
(last_2m + last_m)/59*100000 as last2m_lastm_run_rate,
sum(case when months = '2026-03' then net_sips end)::float/100000 as current_m,
current_m/30*100000 as current_m_run_rate,
null::float as current_m_aop,
null::float as current_m_aop_run_rate,
null::float as current_m_aop_ach
from mf_sip_orders_cte
)

union all
(select 10 as sno,
'Overall SIP' as "parameter",
'lacs' as "unit", last_2q, last_q, last_2m, last_m, null::float as last_m_run_rate,
null::float as last2m_lastm_run_rate, current_m, 
null::float as current_m_run_rate,
null::float as current_m_aop, 
null::float as current_m_aop_run_rate, 
null::float as current_m_aop_ach
from
((select (count(distinct case when status in ('ACTIVE', 'PAUSED') then id end) +
       count(distinct case when status in ('DELETED', 'STOPPED') and date(updated_at) >'2025-09-30' then id end))::float/100000 as last_2q
from mf_transaction.mf_user_sip
where date(created_at) <= '2025-09-30')

left join

(select (count(distinct case when status in ('ACTIVE', 'PAUSED') then id end) +
       count(distinct case when status in ('DELETED', 'STOPPED') and date(updated_at) >'2025-12-30' then id end))::float/100000 as last_q
from mf_transaction.mf_user_sip
where date(created_at) <= '2025-12-31') on 1=1

left join

(select (count(distinct case when status in ('ACTIVE', 'PAUSED') then id end) +
       count(distinct case when status in ('DELETED', 'STOPPED') and date(updated_at) >'2026-12-30' then id end))::float/100000 as last_2m
from mf_transaction.mf_user_sip
where date(created_at) <= '2026-01-31') on 1=1

left join

(select (count(distinct case when status in ('ACTIVE', 'PAUSED') then id end) +
       count(distinct case when status in ('DELETED', 'STOPPED') and date(updated_at) >'2026-01-30' then id end))::float/100000 as last_m
from mf_transaction.mf_user_sip
where date(created_at) <= '2026-02-28') on 1=1

left join

(select count(distinct case when status in ('ACTIVE', 'PAUSED') then id end)::float/100000 as current_m
from mf_transaction.mf_user_sip
where date(created_at) <= '2026-03-30') on 1=1)
)

union all
(
select 11 as "sno", 'MTF Funded Book (Net)' as "parameter", 'Crores' as "unit", 
last_2q, last_q, last_2m, last_m, 
null::float as last_m_run_rate, null::float as last2m_lastm_run_rate, current_m, null::float as current_m_run_rate,
null::float as current_m_aop,
null::float as current_m_aop_run_rate,
null::float as current_m_aop_ach

from

(select funded_amount_in_cr*-1 as last_2q from mtf_cte where sauda_date like '2025-09%')

left join

(select funded_amount_in_cr*-1 as last_q from mtf_cte where sauda_date like '2025-12%') on 1=1

left join

(select funded_amount_in_cr*-1 as last_2m from mtf_cte where sauda_date like '2026-01%') on 1=1

left join

(select funded_amount_in_cr*-1 as last_m from mtf_cte where sauda_date like '2026-02%') on 1=1

left join

(select funded_amount_in_cr*-1 as current_m from mtf_cte where sauda_date like '2026-03%') on 1=1
) 

union all
(
select 12 as "sno", 'MTF Funded Book (Gross)' as "parameter", 'Crores' as "unit", 
last_2q, last_q, last_2m, last_m, 
null::float as last_m_run_rate, null::float as last2m_lastm_run_rate, current_m, null::float as current_m_run_rate,
null::float as current_m_aop,
null::float as current_m_aop_run_rate,
null::float as current_m_aop_ach

from

(select total_net_value_in_cr*-1 as last_2q from mtf_cte where sauda_date like '2025-09%')

left join

(select total_net_value_in_cr*-1 as last_q from mtf_cte where sauda_date like '2025-12%') on 1=1

left join

(select total_net_value_in_cr*-1 as last_2m from mtf_cte where sauda_date like '2026-01%') on 1=1

left join

(select total_net_value_in_cr*-1 as last_m from mtf_cte where sauda_date like '2026-02%') on 1=1

left join

(select total_net_value_in_cr*-1 as current_m from mtf_cte where sauda_date like '2026-03%') on 1=1
)

union all

(select 13 as sno,
'Client Float' as "parameter",
'Crores' as "unit",
last_2q::float/10000000, last_q::float/10000000, last_2m::float/10000000, last_m::float/10000000, null::float as last_m_run_rate,
null::float as last2m_lastm_run_rate, current_m::float/10000000,
null::float as current_m_run_rate, null::float as current_m_aop,
null::float as current_m_aop_run_rate,
null::float as current_m_aop_ach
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
where vdt <= '2026-01-31')
where rnk = 1) on 1=1

left join

(select sum(vdt_running_bal) as last_m from
(select vdt, vdt_running_bal, row_number() over(partition by ucc order by vdt desc, sno desc) as rnk 
from dbo.ledger_staging_new
where vdt <= '2026-02-28')
where rnk = 1) on 1=1

left join

(select sum(vdt_running_bal) as current_m from
(select vdt, vdt_running_bal, row_number() over(partition by ucc order by vdt desc, sno desc) as rnk 
from dbo.ledger_staging_new
where vdt <= '2026-03-30')
where rnk = 1) on 1=1)

)

 union all

(select
14 as "sno",
'Total Brokerage' as "parameter",
'Crores' as "unit",
sum(case when months >= '2025-07' and months <= '2025-09' then bkg end)::float/10000000 as last_2q,
sum(case when months >= '2025-10' and months <= '2025-12' then bkg end)::float/10000000 as last_q,
sum(case when months = '2026-01' then bkg end)::float/10000000 as last_2m,
sum(case when months = '2026-02' then bkg end)::float/10000000 as last_m,
last_m/20*10000000 as last_m_run_rate,
(last_2m + last_m)/41*10000000 as last2m_lastm_run_rate,
sum(case when months = '2026-03' then bkg end)::float/10000000 as current_m,
current_m/(select trade_days from sep_cte where months = '2026-03')*10000000 as current_m_run_rate,
12.5 as current_m_aop,
12.5/20*10000000 as current_m_aop_run_rate,
current_m_run_rate/current_m_aop_run_rate as current_m_aop_ach
from revenue_cte
)

union all

(select
15 as "sno",
'MTF Interest' as "parameter",
'Crores' as "unit",
sum(case when months >= '2025-07' and months <= '2025-09' then interest end)::float/10000000 as last_2q,
sum(case when months >= '2025-10' and months <= '2025-12' then interest end)::float/10000000 as last_q,
sum(case when months = '2026-01' then interest end)::float/10000000 as last_2m,
sum(case when months = '2026-02' then interest end)::float/10000000 as last_m,
last_m/20*10000000 as last_m_run_rate,
(last_2m + last_m)/41*10000000 as last2m_lastm_run_rate,
sum(case when months = '2026-03' then interest end)::float/10000000 as current_m,
current_m/(select trade_days from sep_cte where months = '2026-03')*10000000 as current_m_run_rate,
7.20 as current_m_aop,
7.20/20*10000000 as current_m_aop_run_rate,
current_m_run_rate/current_m_aop_run_rate as current_m_aop_ach
from revenue_cte
)

union all

(select
16 as "sno",
'Total Revenue' as "parameter",
'Crores' as "unit",
sum(case when months >= '2025-07' and months <= '2025-09' then bkg + interest end)::float/10000000 as last_2q,
sum(case when months >= '2025-10' and months <= '2025-12' then bkg + interest end)::float/10000000 as last_q,
sum(case when months = '2026-01' then bkg + interest end)::float/10000000 as last_2m,
sum(case when months = '2026-02' then bkg + interest end)::float/10000000 as last_m,
last_m/20*10000000 as last_m_run_rate,
(last_2m + last_m)/41*1000000 as last2m_lastm_run_rate,
sum(case when months = '2026-03' then bkg + interest end)::float/10000000 as current_m,
current_m/(select trade_days from sep_cte where months = '2026-03')*10000000 as current_m_run_rate,
21.9 as current_m_aop,
21.9/20*10000000 as current_m_aop_run_rate,
current_m_run_rate/current_m_aop_run_rate as current_m_aop_ach
from revenue_cte)
order by 1)

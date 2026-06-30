-- Redash query export
-- id: 21270
-- name: New Query
-- created_at: 2026-03-02T09:45:05.754Z
-- updated_at: 2026-03-02T09:45:39.038Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 115
create or replace view analytics_team.mis_data_prep_lmtd as
(with iru_cte as
(select distinct user_id, min(to_char(date(readiness_date), 'YYYY-MM')) as ir_month 
from mf_paytmmoney.ir_users
where financial_product = 'EQUITY' and sub_product = 'CASH'
group by 1
having ir_month = '2026-02' and min(date(readiness_date)) <= (current_date - interval '1 month')),

user_trades_cte as
(select a.user_id, ft_date, traded_month, orders from
(select distinct client_id as user_id, to_char(date(good_till_days_date), 'YYYY-MM') as traded_month,
 count(distinct order_no) as orders
 from eq_summary.order_summary 
 where date(good_till_days_date) >= '2026-02-01' and date(good_till_days_date) <= (current_date - interval '1 month') and traded_qty > 0
 group by 1,2) a
 
 left join
 
(select distinct user_id, date(first_trade_date) as ft_date
from analytics_team.user_wise_onboarding) b on a.user_id = b.user_id),

mf_new_users_cte as
(
    SELECT  
        pm_user_id AS user_id,
        MIN(DATE(transaction_date)) AS mf_ft_date
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_type = 'PURCHASE'
      AND pm_payment_status = 'PAYMENTDONE'
    GROUP BY pm_user_id),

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
and transaction_date >= '2026-02-01' and transaction_date <= (current_date - interval '1 month')
group by 1) a

left join

(select
to_char(updated_at,'YYYY-MM') as months,
count(id) as deleted_sips
from mf_transaction.mf_user_sip
where status = 'DELETED' and
date(updated_at) >= '2026-02-01' and date(updated_at) <= (current_date - interval '1 month')
group by 1) b on a.months = b.months),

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
            and date(npt_archived_date) <= date(current_date - interval '1 month')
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
        where date(sauda_date) <= date(current_date - interval '1 month')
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
)WHERE rnk = 1),

revenue_cte as(
select a.*, interest from
(select to_char(order_date, 'yyyy-mm') as months,
       sum(brokerage) as bkg
from analytics_team.user_wise_brokerage_daily
where date(order_date) >= '2026-02-01' and date(order_date) <= (current_date - interval '1 month')
group by 1) a

left join

(select to_char(dpc_date, 'yyyy-mm') as months,
       sum(interest_charges) as interest
from dbo.staging_accrual_charges_mtf_history
where date(dpc_date) >= '2026-02-01' and date(dpc_date) <= (current_date - interval '1 month')
group by 1) b on a.months = b.months

)

(select 'Investment Ready' as parameter, count(user_id)::float/100000 as lmtd
from iru_cte)

union all

(select 'Equity Traded: FT Users' as parameter, count(case when ft_date >= '2026-02-01' and ft_date <= (current_date - interval '1 month') then user_id end)::float/100000 as lmtd
from user_trades_cte)

union all

(select 'Equity Traded: Ex-FT Users' as parameter, count(case when ft_date < '2026-02-01'then user_id end)::float/100000 as lmtd
from user_trades_cte)

union all

(select 'Equity Traded MTU' as parameter, count(user_id)::float/100000 as lmtd
from user_trades_cte)

union all

(select 'Total Orders' as parameter, sum(orders)::float/100000 as lmtd
from user_trades_cte)

union all

(select 'MF New User - First Time' as parameter, count(case when mf_ft_date >= '2026-02-01' and mf_ft_date <= (current_date - interval '1 month') then user_id end)::float/100000 as lmtd
from mf_new_users_cte)

union all

(select 'MF New User - Cross Sell' as parameter, count(case when ft_date >= '2026-02-01' and ft_date <= (current_date - interval '1 month') then user_id end)::float/100000 as lmtd
from
(select b.* from
(select user_id, mf_ft_date from mf_new_users_cte) a
join
(select user_id, ft_date from user_trades_cte) b on a.user_id = b.user_id
where to_char(mf_ft_date, 'yyyy-mm') < to_char(ft_date, 'yyyy-mm')))

union all

(select 'MF New SIP' as parameter, sum(new_sips)::float/100000 as lmtd
from mf_sip_orders_cte)

union all

(select 'MF Net SIP' as parameter, sum(net_sips)::float/100000 as lmtd
from mf_sip_orders_cte)

union all

(select 'Overall SIP' as parameter, (count(distinct case when status in ('ACTIVE', 'PAUSED') then id end) +
       count(distinct case when status in ('DELETED', 'STOPPED') and date(updated_at) > (current_date - interval '1 month') then id end))::float/100000 as lmtd
from mf_transaction.mf_user_sip
where date(created_at) <= (current_date - interval '1 month'))

union all

(select 'MTF Funded Book (Net)' as parameter ,funded_amount_in_cr*-1 as lmtd from mtf_cte where to_char(sauda_date, 'yyyy-mm') = '2026-02')

union all

(select 'MTF Funded Book (Gross)' as parameter, total_net_value_in_cr*-1 as lmtd from mtf_cte where to_char(sauda_date, 'yyyy-mm') = '2026-02')

union all

(select 'Client Float' as parameter, sum(vdt_running_bal)::float/10000000 as lmtd from
(select vdt, vdt_running_bal, row_number() over(partition by ucc order by vdt desc, sno desc) as rnk 
from dbo.ledger_staging_new
where vdt <= (current_date - interval '1 month'))
where rnk = 1)

union all

(select 'Total Brokerage' as parameter, sum(bkg)::float/10000000 as lmtd from revenue_cte)

union all

(select 'MTF Interest' as parameter, sum(interest)::float/10000000 as lmtd from revenue_cte)

union all

(select 'Total Revenue' as parameter, sum(bkg + interest)::float/10000000 as lmtd from revenue_cte))

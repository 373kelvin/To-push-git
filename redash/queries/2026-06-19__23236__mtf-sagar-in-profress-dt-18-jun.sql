-- Redash query export
-- id: 23236
-- name: MTF sagar in profress dt 18 jun
-- created_at: 2026-06-18T10:13:05.327Z
-- updated_at: 2026-06-19T11:17:13.742Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with cte_mtf_base as (

SELECT DISTINCT a.user_id as pml_user_id
FROM (
    SELECT DISTINCT user_id
    FROM pf_analytics.user_activity_track
    WHERE created_at >= CURRENT_DATE - INTERVAL '1 year'
) a
LEFT JOIN (
    SELECT
        user_id::varchar AS user_id,
        MIN(readiness_date::date) AS readiness_date
    FROM mf_paytmmoney.ir_users
    WHERE financial_product = 'EQUITY'
      AND sub_product = 'CASH'
    GROUP BY 1
) r
ON a.user_id::varchar = r.user_id
WHERE r.readiness_date IS NOT NULL
),

cte_ir_dates as (
select
cast(user_id as varchar) as pml_user_id,
min(case when sub_product = 'CASH' then readiness_date::date end) as eq_ir_date,
min(case when sub_product = 'FO' then readiness_date::date end) as fo_ir_date,
min(case when sub_product = 'MTF' then readiness_date::date end) as mtf_ir_date
from mf_paytmmoney.ir_users
where financial_product = 'EQUITY'
group by 1
),

cte_first_trade as (
select
client_id::varchar as pml_user_id,
min(case when segment = 'E' then good_till_days_date::date end) as eq_first_trade_date,
min(case when segment = 'D' then good_till_days_date::date end) as fo_first_trade_date,
min(case when segment = 'E' and product = 'F' then good_till_days_date::date end) as mtf_first_trade_date
from eq_summary.order_summary
where traded_qty > 0
group by client_id
),

cte_eq_ft_split as (
select
user_id as pml_user_id,
min(case when eq_orders > 0 then order_date end) as eq_delivery_ft_date,
min(case when int_orders > 0 then order_date end) as eq_intraday_ft_date,
sum(eq_orders) as total_eq_orders,
sum(mtf_orders) as total_mtf_orders,
max(case when mtf_orders > 0 then order_date end) as last_mtf_order_date
from analytics_team.user_wise_orders_daily_v2
group by 1
),




cte_amount_base as (
select
client_id::varchar as pml_user_id,
exch_order_no,
min(good_till_days_date::date) as order_date,
min(segment) as segment,
min(product) as product,
min(product_name) as product_name,
sum(avg_traded_price * traded_qty) as order_amount
from eq_summary.order_summary
where traded_qty > 0
group by client_id, exch_order_no
),


cte_pre_post_mtf as (
select
    a.pml_user_id,

    -- BEFORE MTF
    count(distinct case
        when a.segment = 'D'
        and a.order_date < t.mtf_first_trade_date
        then a.exch_order_no end) as fo_orders_before_mtf,

    avg(case
        when a.segment = 'D'
        and a.order_date < t.mtf_first_trade_date
        then a.order_amount end) as avg_fo_amount_before_mtf,

    count(distinct case
        when a.segment = 'E'
        and a.product not in ('I','B','V','F')
        and a.order_date < t.mtf_first_trade_date
        then a.exch_order_no end) as eq_orders_before_mtf,

    avg(case
        when a.segment = 'E'
        and a.product not in ('I','B','V','F')
        and a.order_date < t.mtf_first_trade_date
        then a.order_amount end) as avg_eq_amount_before_mtf,


    -- AFTER MTF
    count(distinct case
        when a.segment = 'D'
        and a.order_date >= t.mtf_first_trade_date
        then a.exch_order_no end) as fo_orders_after_mtf,

    avg(case
        when a.segment = 'D'
        and a.order_date >= t.mtf_first_trade_date
        then a.order_amount end) as avg_fo_amount_after_mtf,

    count(distinct case
        when a.segment = 'E'
        and a.product not in ('I','B','V','F')
        and a.order_date >= t.mtf_first_trade_date
        then a.exch_order_no end) as eq_orders_after_mtf,

    avg(case
        when a.segment = 'E'
        and a.product not in ('I','B','V','F')
        and a.order_date >= t.mtf_first_trade_date
        then a.order_amount end) as avg_eq_amount_after_mtf

from cte_amount_base a
left join cte_first_trade t
    on a.pml_user_id = t.pml_user_id
where t.mtf_first_trade_date is not null
group by 1
),

cte_avg_amounts as (
select
pml_user_id,
avg(case when segment = 'D' then order_amount end) as avg_amount_fo_orders,
avg(case when segment = 'E' and product not in ('I','B','V','F') then order_amount end) as avg_amount_eq_orders,
avg(case when product_name = 'MTF' then order_amount end) as avg_amount_mtf_orders
from cte_amount_base
group by pml_user_id
),

cte_mtf_ranked as (
select
pml_user_id,
order_amount,
row_number() over (partition by pml_user_id order by order_date, exch_order_no) as rn
from cte_amount_base
where product_name = 'MTF'
),

cte_avg_first3_mtf as (
select
pml_user_id,
avg(order_amount) as avg_amount_first_3_mtf_orders
from cte_mtf_ranked
where rn <= 3
group by pml_user_id
),

cte_mtf_holding_base as (
select
client_id as pml_user_id,
symbol,
good_till_days_date::date as trade_date,
txn_type,
traded_qty,
row_number() over (partition by client_id, symbol order by good_till_days_date) as rn
from eq_summary.order_summary
where status = 'Traded'
and segment = 'E'
and product in ('F')
and traded_qty > 0
),

cte_mtf_cumulative as (
select
a.pml_user_id,
a.symbol,
a.trade_date,
a.txn_type,
a.rn,
sum(case when a.txn_type = 'B' then a.traded_qty else 0 end)
over (partition by a.pml_user_id, a.symbol order by a.trade_date, a.rn rows between unbounded preceding and current row) as cum_buy,
sum(case when a.txn_type = 'S' then a.traded_qty else 0 end)
over (partition by a.pml_user_id, a.symbol order by a.trade_date, a.rn rows between unbounded preceding and current row) as cum_sell
from cte_mtf_holding_base a
),

cte_mtf_cycle as (
select
a.*,
coalesce(
sum(case when a.txn_type = 'S' and a.cum_sell = a.cum_buy then 1 else 0 end)
over (partition by a.pml_user_id, a.symbol order by a.trade_date, a.rn rows between unbounded preceding and 1 preceding),
0) as cycle_num
from cte_mtf_cumulative a
),

cte_mtf_periods as (
select
pml_user_id,
symbol,
cycle_num as cycle,
min(case when txn_type = 'B' then trade_date end) as entry_date,
max(case when txn_type = 'S' and cum_sell = cum_buy then trade_date end) as exit_date
from cte_mtf_cycle
group by pml_user_id, symbol, cycle_num
),

cte_avg_mtf_holding as (
select
pml_user_id,
round(avg(datediff('day', entry_date, coalesce(exit_date, current_date))), 1) as avg_mtf_holding_period
from cte_mtf_periods
group by pml_user_id
),

cte_eq_holding_base as (
select
client_id as pml_user_id,
symbol,
good_till_days_date::date as trade_date,
txn_type,
traded_qty,
row_number() over (partition by client_id, symbol order by good_till_days_date) as rn
from eq_summary.order_summary
where status = 'Traded'
and segment = 'E'
and product not in ('I','B','V','F')
and traded_qty > 0
),

cte_eq_cumulative as (
select
a.pml_user_id,
a.symbol,
a.trade_date,
a.txn_type,
a.rn,
sum(case when a.txn_type = 'B' then a.traded_qty else 0 end)
over (partition by a.pml_user_id, a.symbol order by a.trade_date, a.rn rows between unbounded preceding and current row) as cum_buy,
sum(case when a.txn_type = 'S' then a.traded_qty else 0 end)
over (partition by a.pml_user_id, a.symbol order by a.trade_date, a.rn rows between unbounded preceding and current row) as cum_sell
from cte_eq_holding_base a
),

cte_eq_cycle as (
select
a.*,
coalesce(
sum(case when a.txn_type = 'S' and a.cum_sell = a.cum_buy then 1 else 0 end)
over (partition by a.pml_user_id, a.symbol order by a.trade_date, a.rn rows between unbounded preceding and 1 preceding),
0) as cycle_num
from cte_eq_cumulative a
),

cte_eq_periods as (
select
pml_user_id,
symbol,
cycle_num as cycle,
min(case when txn_type = 'B' then trade_date end) as entry_date,
max(case when txn_type = 'S' and cum_sell = cum_buy then trade_date end) as exit_date
from cte_eq_cycle
group by pml_user_id, symbol, cycle_num
),

cte_avg_eq_holding as (
select
pml_user_id,
round(avg(datediff('day', entry_date, coalesce(exit_date, current_date))), 1) as eq_delivery_avg_holding_period
from cte_eq_periods
group by pml_user_id
)

select
m.pml_user_id,
b.last_visited_date as pml_last_app_visit_date,
b.number_of_app_visited30 as pml_app_visit_count_last_30d,
i.eq_ir_date,
c.eq_delivery_ft_date,
c.eq_intraday_ft_date,
i.fo_ir_date,
t.fo_first_trade_date as fo_ft_date,
i.mtf_ir_date,
t.mtf_first_trade_date as mtf_ft_date,



-- BEFORE 1st MTF
h.fo_orders_before_mtf,
h.fo_orders_before_mtf / nullif(datediff(month, t.fo_first_trade_date, t.mtf_first_trade_date),0) as fo_orders_per_month_before_mtf,
h.avg_fo_amount_before_mtf,

h.eq_orders_before_mtf,
h.eq_orders_before_mtf / nullif(datediff(month, t.eq_first_trade_date, t.mtf_first_trade_date),0) as eq_orders_per_month_before_mtf,
h.avg_eq_amount_before_mtf,

-- AFTER 1st MTF
h.fo_orders_after_mtf,
h.fo_orders_after_mtf / nullif(datediff(month, t.mtf_first_trade_date, current_date)+1,0) as fo_orders_per_month_after_mtf,
h.avg_fo_amount_after_mtf,

h.eq_orders_after_mtf,
h.eq_orders_after_mtf / nullif(datediff(month, t.mtf_first_trade_date, current_date)+1,0) as eq_orders_per_month_after_mtf,
h.avg_eq_amount_after_mtf,
d.avg_amount_fo_orders,
d.avg_amount_eq_orders,
d.avg_amount_mtf_orders,
e.avg_amount_first_3_mtf_orders,
f.avg_mtf_holding_period,
g.eq_delivery_avg_holding_period,
b.mf_aum as mf_aum_latest,
b.eq_aum as eq_delivery_aum_latest,
b.fo_orders as total_fo_orders,
b.fo_orders / nullif(datediff(month, t.fo_first_trade_date, current_date) + 1, 0) as fo_orders_per_month,
c.total_eq_orders / nullif(datediff(month, t.eq_first_trade_date, current_date) + 1, 0) as eq_orders_per_month,
c.total_mtf_orders,
c.total_mtf_orders / nullif(datediff(month, t.mtf_first_trade_date, current_date) + 1, 0) as mtf_orders_per_month,
c.last_mtf_order_date
from cte_mtf_base m
left join cte_ir_dates i on m.pml_user_id = i.pml_user_id
left join cte_first_trade t on m.pml_user_id = t.pml_user_id
left join analytics_team.ever_traded_users_behavoiour4 b on m.pml_user_id = b.user_id
left join cte_eq_ft_split c on m.pml_user_id = c.pml_user_id
left join cte_avg_amounts d on m.pml_user_id = d.pml_user_id
left join cte_avg_first3_mtf e on m.pml_user_id = e.pml_user_id
left join cte_avg_mtf_holding f on m.pml_user_id = f.pml_user_id
left join cte_avg_eq_holding g on m.pml_user_id = g.pml_user_id
left join cte_pre_post_mtf h on m.pml_user_id = h.pml_user_id

limit 100000

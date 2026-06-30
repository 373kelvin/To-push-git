-- Redash query export
-- id: 22135
-- name: D0 - line2 Orders
-- created_at: 2026-04-23T17:47:29.626Z
-- updated_at: 2026-04-23T17:48:14.985Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH base AS (

-- EQ
select   'Eq' as segment
       , case when eq_remarks1 like '%web%' then 'Web'
              when eq_remarks1 like '%paytm%' then 'Mini'
              when eq_remarks1 like '%android%' or eq_remarks1 like '%ios%' then 'Main'
              else 'Other'
         end as platform
       , count(distinct eq_exch_order_no) as orders
       , count(distinct eq_client_id::varchar) as users
from     eq_mo_oms.eq_orders
where    eq_total_traded_qty > 0
and      eq_cf_flag != '-1'
and      eq_msg_code = '2222'
and      eq_good_till_date::date = current_date
group by 1,2

union all

-- FNO
select   'FNO' as segment
       , case when drv_remarks1 like '%web%' then 'Web'
              when drv_remarks1 like '%paytm%' then 'Mini'
              when drv_remarks1 like '%android%' or drv_remarks1 like '%ios%' then 'Main'
              else 'Other'
         end as platform
       , count(distinct drv_exch_order_no) as orders
       , count(distinct drv_client_id::varchar) as users
from     eq_mo_oms.drv_orders
where    drv_total_traded_qty > 0
and      drv_cf_flag != '-1'
and      drv_msg_code = '2222'
and      drv_good_till_date::date = current_date
group by 1,2

union all

-- MTF
select   'MTF' as segment
       , case when eq_remarks1 like '%web%' then 'Web'
              when eq_remarks1 like '%paytm%' then 'Mini'
              when eq_remarks1 like '%android%' or eq_remarks1 like '%ios%' then 'Main'
              else 'Other'
         end as platform
       , count(distinct eq_exch_order_no) as orders
       , count(distinct eq_client_id::varchar) as users
from     eq_mo_oms.eq_orders
where    eq_total_traded_qty > 0
and      eq_msg_code = '2222'
and      eq_product_id = 'F'
and      eq_cf_flag != '-1'
and      eq_good_till_date::date = current_date
group by 1,2

),

overall AS (
select 'Overall' as segment,
       platform,
       count(distinct order_no) as orders,
       count(distinct user_id) as users
from (
    select eq_client_id::varchar as user_id,
           eq_exch_order_no::varchar as order_no,
           case when eq_remarks1 like '%web%' then 'Web'
                when eq_remarks1 like '%paytm%' then 'Mini'
                when eq_remarks1 like '%android%' or eq_remarks1 like '%ios%' then 'Main'
                else 'Other'
           end as platform
    from eq_mo_oms.eq_orders
    where eq_total_traded_qty > 0
    and eq_cf_flag != '-1'
    and eq_msg_code = '2222'
    and eq_good_till_date::date = current_date

    union all

    select drv_client_id::varchar,
           drv_exch_order_no::varchar,
           case when drv_remarks1 like '%web%' then 'Web'
                when drv_remarks1 like '%paytm%' then 'Mini'
                when drv_remarks1 like '%android%' or drv_remarks1 like '%ios%' then 'Main'
                else 'Other'
           end
    from eq_mo_oms.drv_orders
    where drv_total_traded_qty > 0
    and drv_cf_flag != '-1'
    and drv_msg_code = '2222'
    and drv_good_till_date::date = current_date
) t
group by 1,2
),

final_base AS (
select * from base
union all
select * from overall
)

SELECT

-- EQ
sum(case when segment='Eq' and platform='Web' then orders end) as eq_web_orders,
sum(case when segment='Eq' and platform='Web' then users end) as eq_web_users,

sum(case when segment='Eq' and platform='Mini' then orders end) as eq_mini_orders,
sum(case when segment='Eq' and platform='Mini' then users end) as eq_mini_users,

sum(case when segment='Eq' and platform='Main' then orders end) as eq_main_orders,
sum(case when segment='Eq' and platform='Main' then users end) as eq_main_users,

-- FNO
sum(case when segment='FNO' and platform='Web' then orders end) as fno_web_orders,
sum(case when segment='FNO' and platform='Web' then users end) as fno_web_users,

sum(case when segment='FNO' and platform='Mini' then orders end) as fno_mini_orders,
sum(case when segment='FNO' and platform='Mini' then users end) as fno_mini_users,

sum(case when segment='FNO' and platform='Main' then orders end) as fno_main_orders,
sum(case when segment='FNO' and platform='Main' then users end) as fno_main_users,

-- MTF
sum(case when segment='MTF' and platform='Web' then orders end) as mtf_web_orders,
sum(case when segment='MTF' and platform='Web' then users end) as mtf_web_users,

sum(case when segment='MTF' and platform='Mini' then orders end) as mtf_mini_orders,
sum(case when segment='MTF' and platform='Mini' then users end) as mtf_mini_users,

sum(case when segment='MTF' and platform='Main' then orders end) as mtf_main_orders,
sum(case when segment='MTF' and platform='Main' then users end) as mtf_main_users,

-- OVERALL
sum(case when segment='Overall' and platform='Web' then orders end) as overall_web_orders,
sum(case when segment='Overall' and platform='Web' then users end) as overall_web_users,

sum(case when segment='Overall' and platform='Mini' then orders end) as overall_mini_orders,
sum(case when segment='Overall' and platform='Mini' then users end) as overall_mini_users,

sum(case when segment='Overall' and platform='Main' then orders end) as overall_main_orders,
sum(case when segment='Overall' and platform='Main' then users end) as overall_main_users

FROM final_base;

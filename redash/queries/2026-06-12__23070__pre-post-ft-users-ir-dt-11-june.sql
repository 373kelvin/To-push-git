-- Redash query export
-- id: 23070
-- name: pre post FT users IR ( dt .11 june )
-- created_at: 2026-06-12T18:03:59.023Z
-- updated_at: 2026-06-12T18:33:53.132Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with live_orders as (
    select
        eq_client_id::varchar as user_id,
        eq_order_no::varchar as order_no,
        eq_good_till_date::date as ft_date,
        eq_good_till_date as order_creation_time
    from eq_mo_oms.eq_orders
    where eq_total_traded_qty > 0
      and eq_cf_flag != '-1'
      and eq_msg_code = '2222'

    union all

    select
        drv_client_id::varchar as user_id,
        drv_order_no::varchar as order_no,
        drv_good_till_date::date as ft_date,
        drv_good_till_date as order_creation_time
    from eq_mo_oms.drv_orders
    where drv_total_traded_qty > 0
      and drv_cf_flag != '-1'
      and drv_msg_code = '2222'
),

historical_orders as (
    select
        client_id::varchar as user_id,
        order_no::varchar as order_no,
        good_till_days_date::date as ft_date,
        order_creation_time
    from eq_summary.order_summary
    where traded_qty > 0
    and good_till_days_date::date < current_date
),


all_orders as (
    select * from live_orders
    union all
    select * from historical_orders
),




first_trade as (
    select
        user_id,
        ft_date,
        order_creation_time,
        order_no,
        pre_post
    from (
        select
            user_id,
            ft_date,
            order_creation_time,
            order_no,
            row_number() over (partition by user_id order by ft_date asc, order_creation_time asc) as rn,
            case when b.oms_order_no is not null then 'pre' else 'post' end as pre_post 
        from all_orders a
        left join eq_fo_charter.hold_orders b
        on  a.order_no = b.oms_order_no
        
        
    ) t
    where rn = 1 
    
),

base as (
select ft.user_id,ft.ft_date,
channel, pre_post
from first_trade ft

left join analytics_team.user_level_channel_new_attribution ch 
on ft.user_id = ch.user_id

where ft.ft_date >= '2025-10-01'


)


select ft_date, channel,
count(distinct user_id) as ft_total,
count(distinct case when pre_post = 'pre'  then user_id end)  as ft_pre,
count(distinct case when pre_post = 'post' then user_id end)  as ft_post


from base
group by 1, 2
order by 1, 2

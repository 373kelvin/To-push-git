-- Redash query export
-- id: 23068
-- name: New Query
-- created_at: 2026-06-12T17:14:29.206Z
-- updated_at: 2026-06-12T17:14:29.206Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
with first_trade as (
    select
        user_id,
        good_till_days_date::date as ft_date,
        order_creation_time,
        order_no
    from (
        select
            client_id::varchar as user_id,
            good_till_days_date,
            order_creation_time,
            order_no,
            row_number() over (partition by client_id order by good_till_days_date asc, order_creation_time asc) as rn
        from eq_summary.order_summary
        where traded_qty > 0
    ) t
    where rn = 1
),

base as (
select ft.user_id, ft.ft_date, ft.order_creation_time,
channel,

case when ho.oms_order_no is not null then 'pre' else 'post' end as pre_post

from first_trade ft
left join eq_fo_charter.hold_orders ho on ft.order_no = ho.oms_order_no
left join analytics_team.user_level_channel_new_attribution ch on ft.user_id = ch.user_id
where ft.ft_date >= '2025-10-01'
and ft.ft_date <= current_date
)

select ft_date, channel,
count(distinct user_id)                                        as ft_total,
count(distinct case when pre_post = 'pre'  then user_id end)  as ft_pre,
count(distinct case when pre_post = 'post' then user_id end)  as ft_post
from base
group by 1, 2
order by 1, 2

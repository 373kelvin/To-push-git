-- Redash query export
-- id: 23382
-- name: vw_retention_first_trurn_over_flag
-- created_at: 2026-06-25T06:52:20.746Z
-- updated_at: 2026-06-25T07:19:06.649Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
create or replace view analytics_team.vw_retention_first_trurn_over_flag as

with cte as 
(
    SELECT
        client_id,
        (exch_order_time) AS traded_date,
        traded_qty * avg_traded_price AS turnover,
        CASE 
            WHEN traded_qty * avg_traded_price > 0 
                 AND traded_qty * avg_traded_price < 100 THEN '<100'

            WHEN traded_qty * avg_traded_price >= 100 
                 AND traded_qty * avg_traded_price < 1000 THEN '100-1000'

            WHEN traded_qty * avg_traded_price >= 1000 
                 AND traded_qty * avg_traded_price < 10000 THEN '1000-10K'

            ELSE '>10K'
        END AS turnover_bucket,
        row_number() over(partition by client_id order by traded_date asc) as rnk
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
),

ftd as 
(select client_id, to_char(traded_date,'yyyy-mm') as ftd_month, turnover_bucket , turnover from cte where rnk=1),


traded_base as 
(select  distinct client_id, to_char(traded_date,'yyyy-mm') as traded_month from cte),

user_orders as (
    select user_id, to_char(order_date,'yyyy-mm') as order_month, sum(total_orders) as total_orders
    from analytics_team.user_wise_orders_daily_v2
    group by 1,2
)

select channel, ftd_month, traded_month,turnover_bucket, sum(turnover)as trade_value ,  count(distinct client_id ) as users , sum(total_orders) as orders
--,sum(total_orders)/nullif(count(distinct client_id),0) as atpu
from 
(select ftd.client_id,ftd_month, turnover_bucket, traded_base.traded_month, a.channel, u.total_orders , turnover from ftd 
left join traded_base on ftd.client_id = traded_base.client_id 
left join analytics_team.user_level_channel_new_attribution a on ftd.client_id = a.user_id
left join user_orders u on ftd.client_id = u.user_id and traded_base.traded_month = u.order_month)
group by 1,2,3,4

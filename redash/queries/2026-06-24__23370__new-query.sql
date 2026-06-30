-- Redash query export
-- id: 23370
-- name: New Query
-- created_at: 2026-06-24T15:54:13.927Z
-- updated_at: 2026-06-24T15:54:13.927Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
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
(select client_id, to_char(traded_date,'yyyy-mm') as ftd_month, turnover_bucket from cte where rnk=1),

traded_base as 
(select client_id, to_char(traded_date,'yyyy-mm') as traded_month from cte)

select channel, ftd_month, traded_month,turnover_bucket, count(distinct client_id ) as users from 
(select ftd.client_id,ftd_month, turnover_bucket, traded_base.traded_month, a.channel from ftd 
left join traded_base on ftd.client_id = traded_base.client_id 
left join analytics_team.user_level_channel_new_attribution a on ftd.client_id = a.user_id)
group by 1,2,3,4

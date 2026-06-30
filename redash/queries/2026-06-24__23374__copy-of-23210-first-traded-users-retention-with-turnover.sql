-- Redash query export
-- id: 23374
-- name: Copy of (#23210) First Traded Users Retention with Turnover
-- created_at: 2026-06-24T18:53:43.477Z
-- updated_at: 2026-06-24T18:53:43.477Z
-- tags: (none)
-- categories: retention, eq_trading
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

select ftd_month, traded_month,turnover_bucket, count(distinct client_id ) as users from 
(select ftd.client_id,ftd_month, turnover_bucket, traded_base.traded_month from ftd 
left join traded_base on ftd.client_id = traded_base.client_id )
group by 1,2,3

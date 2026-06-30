-- Redash query export
-- id: 23163
-- name: MTF User cohort , First time & repeat
-- created_at: 2026-06-16T16:17:54.349Z
-- updated_at: 2026-06-16T17:54:19.166Z
-- tags: (none)
-- categories: retention, mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT
DATE_TRUNC('month', a.good_till_days_date)::date AS first_order_cohort,
COUNT(DISTINCT a.client_id) AS total_first_time_users,
COUNT(DISTINCT b.client_id) AS repeat_users,

ROUND(COUNT(DISTINCT b.client_id) * 100.0 / COUNT(DISTINCT a.client_id),2) AS repeat_order_pct

FROM (SELECT client_id, good_till_days_date,
ROW_NUMBER() OVER ( PARTITION BY client_id ORDER BY good_till_days_date ) AS rn
FROM eq_summary.order_summary
WHERE traded_qty  > 0
and product in ('F')
) a

LEFT JOIN (SELECT DISTINCT client_id FROM (

        
SELECT client_id,
ROW_NUMBER() OVER ( PARTITION BY client_id ORDER BY good_till_days_date ) AS rn
FROM eq_summary.order_summary
 WHERE traded_qty > 0 
 and product in ('F')) 
WHERE rn >= 2
) b
ON a.client_id = b.client_id
WHERE a.rn = 1
 AND a.good_till_days_date BETWEEN '2026-01-01' AND '2026-05-31'
GROUP BY 1
ORDER BY 1;

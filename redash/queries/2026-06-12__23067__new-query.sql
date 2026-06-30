-- Redash query export
-- id: 23067
-- name: New Query
-- created_at: 2026-06-12T16:31:47.644Z
-- updated_at: 2026-06-12T16:37:22.500Z
-- tags: (none)
-- categories: onboarding, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH first_trade AS (
SELECT user_id, good_till_days_date::date AS ft_date, order_creation_time
FROM (
  SELECT client_id::varchar AS user_id, good_till_days_date, order_creation_time,
  ROW_NUMBER() OVER (PARTITION BY client_id ORDER BY good_till_days_date ASC, order_creation_time ASC) AS rn
FROM eq_summary.order_summary
 WHERE traded_qty > 0) t
   
 WHERE rn = 1
),

base AS (
SELECT
ft.user_id,
ft.ft_date, order_creation_time, ir_ready, channel,

CASE WHEN ft.order_creation_time < ob.ir_ready THEN 'Pre'ELSE 'Post' END as pre_post

FROM first_trade ft
LEFT JOIN analytics_team.user_wise_onboarding ob 
on ft.user_id = ob.user_id
LEFT JOIN analytics_team.user_level_channel_new_attribution ch 
on ft.user_id = ch.user_id
WHERE ft.ft_date >= '2025-10-01'
AND ft.ft_date <= CURRENT_DATE
)

SELECT
ft_date,
channel,
COUNT(DISTINCT user_id) as ft_total,
COUNT(DISTINCT CASE WHEN pre_post = 'Pre'  THEN user_id END)  as ft_pre,
COUNT(DISTINCT CASE WHEN pre_post = 'Post' THEN user_id END)as ft_post
FROM base
GROUP BY 1, 2
ORDER BY 1, 2

-- Redash query export
-- id: 21551
-- name: New Query
-- created_at: 2026-03-23T07:31:18.621Z
-- updated_at: 2026-03-23T07:31:18.621Z
-- tags: (none)
-- categories: onboarding, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT
client_id,
SUM(CASE WHEN good_till_days_date::date BETWEEN ir_ready::date AND ir_ready::date + INTERVAL '30 days'
    THEN COALESCE(traded_qty,0) * COALESCE(avg_traded_price,0) END) AS total_turnover_30d,
        
SUM(CASE WHEN good_till_days_date::date BETWEEN ir_ready::date AND ir_ready::date + INTERVAL '30 days'
    AND segment = 'D'
    THEN COALESCE(traded_qty,0) * COALESCE(avg_traded_price,0) END) AS fno_turnover_30d,
    
SUM(CASE WHEN good_till_days_date::date BETWEEN ir_ready::date AND ir_ready::date + INTERVAL '30 days'
    AND segment = 'E' AND product IN ('I','B','V')
    THEN COALESCE(traded_qty,0) * COALESCE(avg_traded_price,0) END) AS int_turnover_30d,
        
SUM(CASE WHEN good_till_days_date::date BETWEEN ir_ready::date AND ir_ready::date + INTERVAL '30 days'
    AND segment = 'E' AND product NOT IN ('I','B','V')
    THEN COALESCE(traded_qty,0) * COALESCE(avg_traded_price,0) END) AS eq_turnover_30d
        
FROM eq_summary.order_summary
JOIN analytics_team.user_wise_onboarding
    ON user_id::varchar = client_id
WHERE traded_qty > 0
  AND good_till_days_date IS NOT NULL
  AND ir_ready::date >= '2025-09-01'
GROUP BY client_id

-- Redash query export
-- id: 22208
-- name: IR ready never traded , visited main app in last 15 D ; M7 to M24
-- created_at: 2026-04-29T17:19:43.483Z
-- updated_at: 2026-04-29T17:19:43.483Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH ir_base AS (
    SELECT 
        CAST(user_id AS VARCHAR) AS user_id,
        MIN(DATE(readiness_date)) AS ir_ready_date
    FROM mf_paytmmoney.ir_users
    WHERE financial_product = 'EQUITY'
      AND sub_product = 'CASH'
      AND readiness_date IS NOT NULL
      AND user_id NOT IN (
            SELECT DISTINCT client_id 
            FROM eq_summary.order_summary 
            WHERE traded_qty > 0
      )
    GROUP BY 1
),

active_users AS (
    SELECT DISTINCT 
        CAST(user_id AS VARCHAR) AS user_id
    FROM pf_analytics.user_activity_track
    WHERE DATE(created_at) >= CURRENT_DATE - 15
    and lower(platform)  in ('android','ios')
    
),

final_base AS (
    SELECT 
        i.user_id,
        i.ir_ready_date,
        DATE_DIFF('month', i.ir_ready_date, CURRENT_DATE) AS months_since_ready
    FROM ir_base i
    JOIN active_users a
        ON i.user_id = a.user_id
)

SELECT 
    user_id,
    CASE 
        WHEN months_since_ready = 0 THEN 'M0'
        WHEN months_since_ready = 1 THEN 'M1'
        WHEN months_since_ready = 2 THEN 'M2'
        WHEN months_since_ready = 3 THEN 'M3'
        WHEN months_since_ready = 4 THEN 'M4'
        WHEN months_since_ready = 5 THEN 'M5'
        WHEN months_since_ready = 6 THEN 'M6'
        WHEN months_since_ready = 7 THEN 'M7'
        WHEN months_since_ready = 8 THEN 'M8'
        WHEN months_since_ready = 9 THEN 'M9'
        WHEN months_since_ready = 10 THEN 'M10'
        WHEN months_since_ready = 11 THEN 'M11'
        WHEN months_since_ready = 12 THEN 'M12'
        WHEN months_since_ready = 13 THEN 'M13'
        WHEN months_since_ready = 14 THEN 'M14'
        WHEN months_since_ready = 15 THEN 'M15'
        WHEN months_since_ready = 16 THEN 'M16'
        WHEN months_since_ready = 17 THEN 'M17'
        WHEN months_since_ready = 18 THEN 'M18'
        WHEN months_since_ready = 19 THEN 'M19'
        WHEN months_since_ready = 20 THEN 'M20'
        WHEN months_since_ready = 21 THEN 'M21'
        WHEN months_since_ready = 22 THEN 'M22'
        WHEN months_since_ready = 23 THEN 'M23'
        WHEN months_since_ready = 24 THEN 'M24'
        ELSE 'M24+'
    END AS cohort
FROM final_base
WHERE months_since_ready BETWEEN 7 AND 24;

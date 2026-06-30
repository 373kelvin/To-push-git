-- Redash query export
-- id: 22241
-- name: IR not Traded FT
-- created_at: 2026-05-04T09:56:47.202Z
-- updated_at: 2026-05-04T10:55:10.929Z
-- tags: (none)
-- categories: mtf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--create or replace view FT_from_Previous_IR_months_days as 

WITH base AS (
    SELECT 
        user_id,

        readiness_date::date as readiness_date,
        fo_readiness_date::date as fo_readiness_date,
        mtf_readiness_date::date as mtf_readiness_date,

        first_trade_date::date as first_trade_date,
        fo_first_trade_date::date as fo_first_trade_date,
        mtf_first_trade_date::date as mtf_first_trade_date
    FROM analytics_team.ob_data_prep_temp_with_workflow_lk1
),

-- ALL IR READY USERS
all_ir AS (

    SELECT user_id, 'EQ' AS segment, readiness_date AS ready_date
    FROM base
    WHERE readiness_date IS NOT NULL

    UNION ALL

    SELECT user_id, 'FO', fo_readiness_date
    FROM base
    WHERE fo_readiness_date IS NOT NULL

    UNION ALL

    SELECT user_id, 'MTF', mtf_readiness_date
    FROM base
    WHERE mtf_readiness_date IS NOT NULL
),

-- IR READY BUT NOT TRADED
combined AS (

    SELECT 
        user_id,
        'EQ' AS segment,
        readiness_date AS ready_date
    FROM base
    WHERE readiness_date IS NOT NULL
      AND first_trade_date IS NULL

    UNION ALL

    SELECT 
        user_id,
        'FO',
        fo_readiness_date
    FROM base
    WHERE fo_readiness_date IS NOT NULL
      AND fo_first_trade_date IS NULL

    UNION ALL

    SELECT 
        user_id,
        'MTF',
        mtf_readiness_date
    FROM base
    WHERE mtf_readiness_date IS NOT NULL
      AND mtf_first_trade_date IS NULL
)

SELECT 
    a.segment,
    'MONTH' AS period,
    DATE_TRUNC('month', a.ready_date)::date AS period_date,

    COUNT(DISTINCT a.user_id) AS total_ir_users,

    COUNT(DISTINCT c.user_id) AS ir_not_traded_ft,

    COUNT(DISTINCT CASE 
        WHEN DATE_DIFF('month', DATE_TRUNC('month', c.ready_date), DATE_TRUNC('month', current_date)) = 0 
        THEN c.user_id END) AS bucket_0,

    COUNT(DISTINCT CASE 
        WHEN DATE_DIFF('month', DATE_TRUNC('month', c.ready_date), DATE_TRUNC('month', current_date)) = 1 
        THEN c.user_id END) AS bucket_1,

    COUNT(DISTINCT CASE 
        WHEN DATE_DIFF('month', DATE_TRUNC('month', c.ready_date), DATE_TRUNC('month', current_date)) = 2 
        THEN c.user_id END) AS bucket_2,

    COUNT(DISTINCT CASE 
        WHEN DATE_DIFF('month', DATE_TRUNC('month', c.ready_date), DATE_TRUNC('month', current_date)) >= 3 
        THEN c.user_id END) AS bucket_3_plus

FROM all_ir a
LEFT JOIN combined c
    ON a.user_id = c.user_id
   AND a.segment = c.segment
   AND a.ready_date = c.ready_date

GROUP BY 1,2,3
ORDER BY segment, period, period_date;

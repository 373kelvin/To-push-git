-- Redash query export
-- id: 22257
-- name: MOM mtf ir
-- created_at: 2026-05-05T15:10:50.075Z
-- updated_at: 2026-05-05T15:10:50.075Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH mtf_ir_base AS (
    SELECT DISTINCT 
        CAST(user_id AS VARCHAR) AS user_id,
        MIN(CASE WHEN sub_product = 'MTF' THEN readiness_date::date END) AS mtf_readiness_date
    FROM mf_paytmmoney.ir_users
    WHERE financial_product = 'EQUITY'
    GROUP BY 1
)

SELECT 
    DATE_TRUNC('month', mtf_readiness_date)::date AS month,
    COUNT(DISTINCT user_id) AS mtf_ir_users
FROM mtf_ir_base
WHERE mtf_readiness_date IS NOT NULL
GROUP BY 1
ORDER BY 1 DESC;

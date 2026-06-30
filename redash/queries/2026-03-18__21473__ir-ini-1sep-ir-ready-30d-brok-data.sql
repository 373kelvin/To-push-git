-- Redash query export
-- id: 21473
-- name: Ir ini >  1sep , ir ready + 30d brok data
-- created_at: 2026-03-18T07:38:25.971Z
-- updated_at: 2026-03-18T08:29:58.908Z
-- tags: (none)
-- categories: onboarding, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT
    a.user_id,
    a.ir_initiation_date::date AS ir_ini_date,
    a.ir_ready::date           AS ir_ready_date,
    b.months                   AS ebu_base_month,
    b.ebu_base_type,
    b.last_trade_date_asof,
    
    -- Brokerage first 30 days
    SUM(CASE WHEN c.order_date::date BETWEEN a.ir_ready::date AND a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(c.fno_brokerage,0) END)   AS fno_brokerage_first_30,
    SUM(CASE WHEN c.order_date::date BETWEEN a.ir_ready::date AND a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(c.eq_brokerage,0) END)    AS eq_brokerage_first_30,
    SUM(CASE WHEN c.order_date::date BETWEEN a.ir_ready::date AND a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(c.mtf_brokerage,0) END)   AS mtf_brokerage_first_30,
    SUM(CASE WHEN c.order_date::date BETWEEN a.ir_ready::date AND a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(c.int_brokerage,0) END)   AS int_brokerage_first_30,
    
    -- Brokerage after 30 days
    SUM(CASE WHEN c.order_date::date > a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(c.fno_brokerage,0) END)                             AS fno_brokerage_after_30,
    SUM(CASE WHEN c.order_date::date > a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(c.eq_brokerage,0) END)                              AS eq_brokerage_after_30,
    SUM(CASE WHEN c.order_date::date > a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(c.mtf_brokerage,0) END)                             AS mtf_brokerage_after_30,
    SUM(CASE WHEN c.order_date::date > a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(c.int_brokerage,0) END)                             AS int_brokerage_after_30

FROM analytics_team.user_wise_onboarding a
LEFT JOIN (
    SELECT *
    FROM (
        SELECT *,
               ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY months DESC) AS rn
        FROM analytics_team.ebu_base_mom_v4
    ) t
    WHERE rn = 1
) b ON b.user_id = a.user_id
LEFT JOIN analytics_team.user_wise_brokerage_daily_v2 c
    ON c.user_id = a.user_id
WHERE a.ir_initiation_date >= '2025-09-01'
  AND b.last_trade_date_asof IS NOT NULL
GROUP BY a.user_id, a.ir_initiation_date, a.ir_ready, b.months, b.ebu_base_type, b.last_trade_date_asof
ORDER BY a.ir_initiation_date;

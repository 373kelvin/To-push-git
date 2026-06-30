-- Redash query export
-- id: 21498
-- name: Turnover, Brokerage, Orders data with user ir_ini > 1 Sep 2025 + base
-- created_at: 2026-03-19T04:26:57.088Z
-- updated_at: 2026-03-19T04:26:57.088Z
-- tags: (none)
-- categories: onboarding, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT
    a.user_id,
    a.ir_initiation_date::date AS ir_ini_date,
    a.ir_ready::date           AS ir_ready_date,
   -- b.months                   AS ebu_base_month,
    b.ebu_base_type,
    b.last_trade_date_asof,
    --Turnover both --
    COALESCE(e.turnover_first_30, 0) AS turnover_first_30,
    COALESCE(e.turnover_after_30, 0) AS turnover_after_30,
  
    
    -- ===== BROKERAGE (FIRST 30) =====
    SUM(CASE WHEN c.order_date::date BETWEEN a.ir_ready::date AND a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(c.fno_brokerage,0) END) AS fno_brokerage_first_30,
    SUM(CASE WHEN c.order_date::date BETWEEN a.ir_ready::date AND a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(c.eq_brokerage,0) END)  AS eq_brokerage_first_30,
    SUM(CASE WHEN c.order_date::date BETWEEN a.ir_ready::date AND a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(c.mtf_brokerage,0) END) AS mtf_brokerage_first_30,
    -- ===== BROKERAGE (AFTER 30) =====
    SUM(CASE WHEN c.order_date::date > a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(c.fno_brokerage,0) END) AS fno_brokerage_after_30,
    SUM(CASE WHEN c.order_date::date > a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(c.eq_brokerage,0) END)  AS eq_brokerage_after_30,
    SUM(CASE WHEN c.order_date::date > a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(c.mtf_brokerage,0) END) AS mtf_brokerage_after_30,
    -- ===== ORDERS (FIRST 30) =====
    SUM(CASE WHEN d.order_date::date BETWEEN a.ir_ready::date AND a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(d.eq_orders,0) END)  AS eq_orders_first_30,
    SUM(CASE WHEN d.order_date::date BETWEEN a.ir_ready::date AND a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(d.fo_orders,0) END)  AS fo_orders_first_30,
    SUM(CASE WHEN d.order_date::date BETWEEN a.ir_ready::date AND a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(d.int_orders,0) END) AS int_orders_first_30,
    SUM(CASE WHEN d.order_date::date BETWEEN a.ir_ready::date AND a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(d.mtf_orders,0) END) AS mtf_orders_first_30,
    -- ===== ORDERS (AFTER 30) =====
    SUM(CASE WHEN d.order_date::date > a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(d.eq_orders,0) END)  AS eq_orders_after_30,
    SUM(CASE WHEN d.order_date::date > a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(d.fo_orders,0) END)  AS fo_orders_after_30,
    SUM(CASE WHEN d.order_date::date > a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(d.int_orders,0) END) AS int_orders_after_30,
    SUM(CASE WHEN d.order_date::date > a.ir_ready::date + INTERVAL '30 days' THEN COALESCE(d.mtf_orders,0) END) AS mtf_orders_after_30
FROM analytics_team.user_wise_onboarding a
LEFT JOIN (
    SELECT *
    FROM (
        SELECT *, ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY months DESC) rn
        FROM analytics_team.ebu_base_mom_v4
    ) t
    WHERE rn = 1
) b ON b.user_id = a.user_id
LEFT JOIN analytics_team.user_wise_brokerage_daily_v2 c
    ON c.user_id = a.user_id
LEFT JOIN analytics_team.user_wise_orders_daily_v2 d
    ON d.user_id = a.user_id

-- preagg turnover as its cozing row explosion 
LEFT JOIN (
    SELECT
        e.client_id,
        SUM(CASE WHEN e.good_till_days_date::date BETWEEN a.ir_ready::date AND a.ir_ready::date + INTERVAL '30 days' 
            THEN COALESCE(e.traded_qty,0) * COALESCE(e.avg_traded_price,0) END) AS turnover_first_30,
        SUM(CASE WHEN e.good_till_days_date::date > a.ir_ready::date + INTERVAL '30 days' 
            THEN COALESCE(e.traded_qty,0) * COALESCE(e.avg_traded_price,0) END) AS turnover_after_30
    FROM eq_summary.order_summary e
    JOIN analytics_team.user_wise_onboarding a 
        ON e.client_id = a.user_id::varchar
    WHERE e.good_till_days_date::date >= '2025-09-01'
    GROUP BY e.client_id
) e ON e.client_id = a.user_id::varchar


WHERE a.ir_initiation_date::date >= '2025-09-01'
  AND b.last_trade_date_asof IS NOT NULL
GROUP BY a.user_id, a.ir_initiation_date, a.ir_ready, b.months, b.ebu_base_type, b.last_trade_date_asof, e.turnover_first_30, e.turnover_after_30
ORDER BY a.ir_initiation_date;



--notes:
-- Brokerage (c) and Orders (d) tables are already pre-aggregated daily views — meaning they likely have
-- one row per user per date,so joining them together was fine, no explosion.
-- But eq_summary.order_summary is a raw transactional table — every single trade is its own row. 
-- So one user could have thousands of rows in that table, and when you joined it on just user_id,
-- every brokerage/orders row multiplied against every order_summary row for that user.

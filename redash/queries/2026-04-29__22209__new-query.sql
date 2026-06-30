-- Redash query export
-- id: 22209
-- name: New Query
-- created_at: 2026-04-29T17:40:43.118Z
-- updated_at: 2026-04-29T17:40:43.118Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH brokerage AS (
    SELECT
        u.user_id::varchar,
        t.exchange_order_no,
        t.trade_time::date AS trade_date,
        SUM(t.brokerage) AS brokerage,
        t.ucc
    FROM (
        SELECT ucc, exchange_order_no, trade_time, brokerage FROM dbo.vw_cls_trade
        UNION ALL
        SELECT ucc, exchange_order_no, trade_time, brokerage FROM dbo.vw_cls_trade_fno
    ) t
    LEFT JOIN mf_paytmmoney.user_onboarding_details u
        ON t.ucc = u.equity_ucc
    GROUP BY 1,2,3,5
),
orders AS (
    SELECT 
        a.client_id::varchar,
        a.exch_order_no,
        a.segment,
        a.good_till_days_date::date AS order_date,
        COALESCE(a.traded_qty,0) * COALESCE(a.avg_traded_price,0) AS turnover
    FROM eq_summary.order_summary a
    
    JOIN analytics_team.temp_04_2025_prm_prt b
      ON a.client_id::varchar = b.user_id::varchar
    WHERE a.good_till_days_date >= '2025-04-01'
    AND traded_qty > 0
)
SELECT 
    o.client_id,
    TO_CHAR(o.order_date, 'YYYY-MM') AS month,
    -- Orders
    COUNT(DISTINCT o.exch_order_no) AS total_orders,
    COUNT(DISTINCT CASE WHEN o.segment = 'E' THEN o.exch_order_no END) AS eq_orders,
    COUNT(DISTINCT CASE WHEN o.segment = 'D' THEN o.exch_order_no END) AS fo_orders,
    -- Brokerage
    SUM(b.brokerage) AS total_brokerage,
    SUM(CASE WHEN o.segment = 'E' THEN b.brokerage END) AS eq_brokerage,
    SUM(CASE WHEN o.segment = 'D' THEN b.brokerage END) AS fo_brokerage,
    -- Turnover
    SUM(o.turnover) AS total_turnover,
    SUM(CASE WHEN o.segment = 'E' THEN o.turnover END) AS eq_turnover,
    SUM(CASE WHEN o.segment = 'D' THEN o.turnover END) AS fo_turnover
FROM orders o
LEFT JOIN brokerage b
  ON o.exch_order_no = b.exchange_order_no
 AND o.client_id = b.user_id
 AND o.order_date = b.trade_date
GROUP BY 1,2;

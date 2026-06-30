-- Redash query export
-- id: 22675
-- name: AG : ETF Daily Orders DOD Table
-- created_at: 2026-05-21T17:34:27.392Z
-- updated_at: 2026-05-21T17:37:00.039Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH daily_etf_activity AS (
    SELECT 
        order_creation_time::DATE AS txn_date,
        COUNT(DISTINCT CASE WHEN platform_name = 'system-sip' THEN client_id END) AS sip_users,
        COUNT(DISTINCT CASE WHEN COALESCE(platform_name, '') != 'system-sip' THEN client_id END) AS lumpsum_users,
        SUM(CASE WHEN platform_name = 'system-sip' THEN 1 ELSE 0 END) AS total_sip_txns,
        SUM(CASE WHEN COALESCE(platform_name, '') != 'system-sip' THEN 1 ELSE 0 END) AS lumpsum_txns,
        COUNT(order_no) AS total_orders,
        SUM(traded_qty * avg_traded_price)/10^6 AS total_turnover_in_Cr
    FROM eq_summary.order_summary 
    WHERE exch_instrument_type = 'ETF'
      AND status = 'Traded'
      AND traded_qty > 0
    GROUP BY order_creation_time::DATE
),
first_time_sips AS (
    SELECT first_sip_date AS txn_date, COUNT(sip_id) AS new_sips_started
    FROM (
        SELECT b.sip_id, MIN(c.order_creation_time::DATE) AS first_sip_date
        FROM eq_fo.sip_order b
        INNER JOIN eq_summary.order_summary c ON b.order_id = c.order_no
        WHERE c.platform_name = 'system-sip'
          AND c.exch_instrument_type = 'ETF'
          AND c.status = 'Traded'
          AND c.traded_qty > 0
        GROUP BY b.sip_id
    ) first_executions
    GROUP BY first_sip_date
)
SELECT 
    t.txn_date AS "date",
    t.sip_users AS "SIP Users",
    COALESCE(s.new_sips_started, 0) AS "New SIPs",
    t.total_sip_txns AS "Total SIPs",
    t.lumpsum_users AS "LumpSUM Users",
    t.lumpsum_txns AS "Lumpsum Txn",
    t.total_orders AS "Total Order (SIP + LUMPSUM)",
    ROUND(t.total_turnover_in_Cr, 2) AS "Total Turnover"
FROM daily_etf_activity t
LEFT JOIN first_time_sips s ON t.txn_date = s.txn_date
ORDER BY t.txn_date DESC;

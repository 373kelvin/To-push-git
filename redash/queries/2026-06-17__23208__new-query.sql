-- Redash query export
-- id: 23208
-- name: New Query
-- created_at: 2026-06-17T17:12:32.907Z
-- updated_at: 2026-06-17T17:13:59.082Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH daily_trades AS (
SELECT client_id,
exch_order_time::date AS trade_date, txn_type, traded_qty,avg_traded_price,
(traded_qty * avg_traded_price) AS turnover

FROM eq_summary.order_summary

WHERE status = 'Traded'
AND segment = 'E'
AND product = 'F'
AND product NOT IN ('I','B','V') 
AND traded_qty > 0
AND client_id = '1000091363'   
)

SELECT 
client_id,
trade_date,
SUM(CASE WHEN txn_type = 'B' THEN turnover ELSE 0 END) AS buy_turnover,
SUM(CASE WHEN txn_type = 'S' THEN turnover ELSE 0 END) AS sell_turnover,
SUM(turnover) AS total_daily_turnover,
COUNT(CASE WHEN txn_type = 'B' THEN 1 END) AS buy_trades,
COUNT(CASE WHEN txn_type = 'S' THEN 1 END) AS sell_trades
FROM daily_trades
GROUP BY 1,2
ORDER BY 1,2

-- Redash query export
-- id: 21459
-- name: PNL data for specific user
-- created_at: 2026-03-17T19:49:56.282Z
-- updated_at: 2026-03-17T19:54:14.713Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT
    m.client_id,
    m.symbol,
    CAST(m.buy_date AS DATE) AS buy_date,        
    CAST(m.sell_date AS DATE) AS sell_date,
    m.qty,
    m.buy_price,
    m.sell_price,
    CASE  WHEN m.sell_price IS NOT NULL THEN (m.sell_price - m.buy_price) * m.qty END AS pnl,
    CASE  WHEN m.sell_date IS NOT NULL THEN DATEDIFF(day, m.buy_date, m.sell_date) END AS holding_days
    
FROM
(SELECT
b.client_id,b.symbol, b.buy_date,
s.trade_date AS sell_date,          
LEAST(b.traded_qty, COALESCE(s.traded_qty, b.traded_qty)) AS qty,
b.avg_traded_price AS buy_price,
s.avg_traded_price AS sell_price 

FROM (SELECT
client_id, symbol,traded_qty, avg_traded_price,
CAST(good_till_days_date AS DATE) AS buy_date,   
ROW_NUMBER() OVER (PARTITION BY client_id, symbol ORDER BY good_till_days_date) AS seq
FROM eq_summary.order_summary
WHERE status = 'Traded'
AND segment = 'E'
AND txn_type = 'B'
AND product NOT IN ('I','B','V')
AND traded_qty > 0
AND client_id = '270669836' ) b


LEFT JOIN(
SELECT client_id, symbol, traded_qty,avg_traded_price, CAST(good_till_days_date AS DATE) AS trade_date,  
ROW_NUMBER() OVER (PARTITION BY client_id, symbol ORDER BY good_till_days_date) AS seq
FROM eq_summary.order_summary
WHERE status = 'Traded'
AND segment = 'E'
AND txn_type = 'S'
AND product NOT IN ('I','B','V')
AND traded_qty > 0
AND client_id = '270669836') s
ON b.client_id = s.client_id
AND b.symbol = s.symbol
AND b.seq = s.seq ) m


ORDER BY m.symbol, m.buy_date;

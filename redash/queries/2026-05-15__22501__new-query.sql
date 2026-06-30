-- Redash query export
-- id: 22501
-- name: New Query
-- created_at: 2026-05-15T06:20:19.419Z
-- updated_at: 2026-05-15T06:20:19.419Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT exchange_order_no, ucc, exchange, trade_time, brokerage
FROM dbo.vw_cls_trade

WHERE exchange_order_no = '1000000017642364'
 -- AND date(trade_time) BETWEEN '2026-03-01' AND '2026-03-31';

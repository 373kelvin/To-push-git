-- Redash query export
-- id: 21401
-- name: New Query
-- created_at: 2026-03-12T19:28:41.369Z
-- updated_at: 2026-03-12T19:28:41.369Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT paytm_req_id, client_id, security_id, exch_instrument_type,
       order_creation_time, platform_name, status, traded_qty ,exch_order_time
FROM eq_summary.order_summary
WHERE client_id = '296354297'
AND platform_name = 'system-sip'
AND order_creation_time BETWEEN '2026-03-09 00:00:00' AND '2026-03-11 23:59:59'
ORDER BY order_creation_time DESC;

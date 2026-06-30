-- Redash query export
-- id: 21790
-- name: 24 mar 2026capso dbo.TRADE1_C_vIEW
-- created_at: 2026-04-06T14:03:49.475Z
-- updated_at: 2026-04-06T14:03:49.475Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 162
-- SELECT TOP 10000 *
-- FROM dbo.TRADE1_C_vIEW;

SELECT 

    COUNT(*) AS total_trades,
    SUM(total_brokerage) AS total_brokerage,
    sum(delivery_brokerage) as delivery_brokerage,
    sum(trade_brokerage) as trade_brokerage
FROM dbo.TRADE1_C_vIEW
WHERE trade_date >= '2026-03-24 00:00:00'
  AND trade_date <  '2026-03-25 00:00:00';

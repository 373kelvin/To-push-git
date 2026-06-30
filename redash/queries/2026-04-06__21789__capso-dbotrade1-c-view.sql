-- Redash query export
-- id: 21789
-- name: capso dbo.TRADE1_C_vIEW
-- created_at: 2026-04-06T13:49:42.742Z
-- updated_at: 2026-04-06T13:50:11.341Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 162
-- SELECT TOP 10000 *
-- FROM dbo.TRADE1_C_vIEW;

SELECT 
    SUM(total_brokerage) AS total_brokerage,
    sum(delivery_brokerage) as delivery_brokerage,
    sum(trade_brokerage) as trade_brokerage
FROM dbo.TRADE1_C_vIEW
WHERE trade_date >= '2026-04-02 00:00:00'
  AND trade_date <  '2026-04-03 00:00:00';

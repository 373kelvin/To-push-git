-- Redash query export
-- id: 21408
-- name: New Query
-- created_at: 2026-03-13T11:08:56.797Z
-- updated_at: 2026-03-13T11:08:56.797Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
    so.sip_id,
    so.client_id,
    so.sip_date,
    so.status AS sip_order_status,
    os.order_date,
    os.order_status,
    os.traded_qty,
    os.avg_traded_price
FROM eq_fo.sip_order so
LEFT JOIN analytics_team.vw_stock_sip_order_summary os
    ON so.sip_id = os.sip_id
   -- AND so.client_id = os.client_id
    AND so.sip_date = os.order_date
--WHERE so.client_id = 1726999422
AND so.sip_id IN (1925278, 1925279)
ORDER BY so.sip_date DESC;

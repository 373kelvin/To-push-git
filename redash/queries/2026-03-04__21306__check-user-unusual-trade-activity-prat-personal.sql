-- Redash query export
-- id: 21306
-- name: Check user unusual trade activity ( prat personal )
-- created_at: 2026-03-04T14:30:32.430Z
-- updated_at: 2026-03-04T14:30:32.430Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT DISTINCT client_id
FROM eq_summary.order_summary
WHERE traded_qty > 0
  AND exch_order_time::DATE BETWEEN '2021-01-01' AND '2021-12-31'  -- ✅ traded in 2021

  AND client_id NOT IN (
      SELECT DISTINCT client_id
      FROM eq_summary.order_summary
      WHERE traded_qty > 0
        AND exch_order_time::DATE BETWEEN '2023-01-01' AND '2023-12-31'  -- ✅ not in 2023
  )

  AND client_id IN (
      SELECT DISTINCT client_id
      FROM eq_summary.order_summary
      WHERE traded_qty > 0
        AND exch_order_time::DATE BETWEEN '2024-01-01' AND '2025-12-31'  -- ✅ came back in 2024 or 2025
  )

  AND client_id NOT IN (
      SELECT DISTINCT client_id
      FROM eq_summary.order_summary
      WHERE traded_qty > 0
        AND exch_order_time::DATE BETWEEN '2026-01-01' AND '2026-12-31'  -- ✅ no trade in 2026
  );

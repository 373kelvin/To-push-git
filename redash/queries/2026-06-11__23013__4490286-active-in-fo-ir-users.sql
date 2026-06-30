-- Redash query export
-- id: 23013
-- name: 4490286 active in FO ir_users
-- created_at: 2026-06-11T10:53:29.307Z
-- updated_at: 2026-06-11T10:54:59.923Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT user_id, status, financial_product, sub_product , readiness_date
FROM mf_paytmmoney.ir_users
WHERE user_id IN (4490286)
  AND financial_product = 'EQUITY';

-- Redash query export
-- id: 23014
-- name: 4490286 user not in ir_revoke_users
-- created_at: 2026-06-11T11:18:42.180Z
-- updated_at: 2026-06-11T11:21:30.232Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT *
FROM mf_paytmmoney.ir_revoke_users
WHERE user_id IN (4490286)
 -- AND financial_product = 'EQUITY'
--   AND is_active = 1;

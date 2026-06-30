-- Redash query export
-- id: 22815
-- name: List of Users Opted for Monthly Settlement
-- created_at: 2026-05-29T11:23:38.310Z
-- updated_at: 2026-05-29T15:11:30.338Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH settlement_users AS (select  distinct user_id,fund_settlement_cycle as settlement_preference
from mf_kyc.kyc_user_details where fund_settlement_cycle=1),
 


ucc AS (
    SELECT DISTINCT
        user_id::VARCHAR AS user_id,
        equity_ucc::VARCHAR AS ucc
    FROM mf_paytmmoney.user_onboarding_details
),

base_users AS (
    SELECT 
        user_id::VARCHAR AS user_id,
        readiness_date
    FROM mf_paytmmoney.ir_users where financial_product = 'EQUITY'
      AND sub_product = 'CASH'
)

SELECT
    s.user_id,
    u.ucc,
    s.settlement_preference,
    b.readiness_date AS enrollment_date
FROM settlement_users s
LEFT JOIN ucc u
    ON s.user_id = u.user_id
LEFT JOIN base_users b
    ON s.user_id = b.user_id
where ucc is not null and enrollment_date is not null

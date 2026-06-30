-- Redash query export
-- id: 21385
-- name: Dp_dpc_flag
-- created_at: 2026-03-11T11:50:44.085Z
-- updated_at: 2026-03-11T11:53:24.034Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT 
b.user_id,
CASE WHEN MAX(dp_charges) > 0 OR MAX(dpc_charges) > 0 THEN 1 ELSE 0 END AS dp_dpc_flag
FROM dbo.staging_accrual_charges a
LEFT JOIN mf_paytmmoney.user_onboarding_details b 
ON a.party_code = b.equity_ucc
WHERE DATE_TRUNC('month', dpc_date) = DATE_TRUNC('month', CURRENT_DATE)
GROUP BY b.user_id

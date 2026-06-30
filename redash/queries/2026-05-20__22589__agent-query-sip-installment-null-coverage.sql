-- Redash query export
-- id: 22589
-- name: AGENT QUERY: SIP installment null coverage
-- created_at: 2026-05-20T05:11:46.444Z
-- updated_at: 2026-05-20T05:11:46.444Z
-- tags: agent-query, silver-validation
-- categories: mf
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- description: Agent validation query — checks null coverage of installment_number and no_of_installments for Silver 2 design. DO NOT EDIT.
SELECT
    COUNT(*)                                                          AS total_sip_rows,
    SUM(CASE WHEN installment_number IS NOT NULL THEN 1 ELSE 0 END)   AS has_installment_number,
    SUM(CASE WHEN no_of_installments IS NOT NULL THEN 1 ELSE 0 END)  AS has_no_of_installments,
    SUM(CASE WHEN sip_registration_number IS NOT NULL THEN 1 ELSE 0 END) AS has_sip_reg_number,
    SUM(CASE WHEN mf_sip_entity IS NOT NULL THEN 1 ELSE 0 END)       AS has_mf_sip_entity,
    SUM(CASE WHEN bse_sip_date IS NOT NULL THEN 1 ELSE 0 END)        AS has_bse_sip_date,
    SUM(CASE WHEN start_date IS NOT NULL THEN 1 ELSE 0 END)          AS has_start_date,
    ROUND(100.0 * SUM(CASE WHEN installment_number IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_has_installment_number,
    ROUND(100.0 * SUM(CASE WHEN no_of_installments IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_has_no_of_installments
FROM mf_transaction.mf_transaction
WHERE sip_frequency IS NOT NULL
   OR mf_sip_entity IS NOT NULL
   OR UPPER(COALESCE(pm_investment_type, '')) LIKE '%SIP%'

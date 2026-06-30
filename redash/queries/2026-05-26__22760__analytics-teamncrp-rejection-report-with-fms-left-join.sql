-- Redash query export
-- id: 22760
-- name: analytics_team.NCRP_Rejection_Report ( with fms left join )
-- created_at: 2026-05-26T11:14:48.545Z
-- updated_at: 2026-05-26T11:16:57.059Z
-- tags: (none)
-- categories: payments
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select * from analytics_team.NCRP_Rejection_Report a
left join (with ucc AS (
    SELECT DISTINCT user_id::VARCHAR AS user_id, 
                    equity_ucc::VARCHAR AS equity_ucc
    FROM mf_paytmmoney.user_onboarding_details
),


ledger AS (
    SELECT  CAST(n.user_id AS VARCHAR)        AS user_id,
                    CAST(n.equity_ucc AS VARCHAR)      AS equity_ucc,
                    CAST(m.vdt_running_bal AS BIGINT)  AS ledger
    FROM (
        SELECT ucc, vdt_running_bal,
               ROW_NUMBER() OVER (PARTITION BY ucc ORDER BY voucher_date DESC, sno DESC) AS rnk
        FROM dbo.ledger_staging_new
    ) m
    JOIN ucc n ON CAST(m.ucc AS VARCHAR) = CAST(n.equity_ucc AS VARCHAR)
    WHERE m.rnk = 1
)


SELECT 
    customer_id,
    ledger,
    SUM(amount) AS total_amount
    
    
FROM eq_fms.fms_txn  a
left join ledger b
on a.customer_id = b.user_id
where fms_txn_type IN ('D','M','H','Q')
AND fms_status = 'F'
AND payment_error_code = 'NCRP'

GROUP BY 1,2
)b
on a.user_id = b.customer_id

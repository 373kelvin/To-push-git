-- Redash query export
-- id: 22563
-- name: New Query
-- created_at: 2026-05-19T09:28:58.301Z
-- updated_at: 2026-05-19T09:30:19.167Z
-- tags: (none)
-- categories: mf
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
    distinct pm_user_id::varchar AS user_id
   --MIN(transaction_date::date) AS first_sip_date
   
FROM mf_transaction.mf_transaction
WHERE pm_transaction_type = 'PURCHASE'
  AND pm_payment_status = 'PAYMENTDONE'
  AND pm_investment_type = 'SIP'
  AND transaction_date IS NOT NULL
  AND transaction_date::date >= DATE_TRUNC('month', CURRENT_DATE)
  AND transaction_date::date <= CURRENT_DATE
GROUP BY 1;

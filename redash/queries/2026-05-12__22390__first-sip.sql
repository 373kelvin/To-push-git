-- Redash query export
-- id: 22390
-- name: First Sip
-- created_at: 2026-05-12T11:05:35.870Z
-- updated_at: 2026-05-12T11:05:49.379Z
-- tags: (none)
-- categories: mf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select   cast(pm_user_id as varchar) as user_id
       , min(transaction_date::date) as first_mf_transacted
       , MIN(CASE WHEN pm_investment_type = 'SIP' THEN date(trade_date) END) AS first_sip_date
       , MIN(CASE WHEN pm_investment_type = 'LUMPSUM' THEN date(trade_date) END) AS first_lumpsum_date
from     mf_transaction.mf_transaction
where    pm_transaction_type   = 'PURCHASE'
and      pm_transaction_status = 'SUCCESS'
and      pm_payment_status     = 'PAYMENTDONE'
and      transaction_date is not null
group by 1
having first_sip_date = '2026-05-11'

-- Redash query export
-- id: 22735
-- name: Ucc is generated in Oct'25 to Mar'26 but IR not active
-- created_at: 2026-05-25T08:35:36.761Z
-- updated_at: 2026-05-25T10:52:37.266Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select * from 
(select user_id, equity_ucc from mf_paytmmoney.user_onboarding_details
where date(created_at) between '2025-10-01 00:00:00' and '2026-03-31 23:59:59' ) a
left join
(
SELECT DISTINCT user_id, status
     FROM mf_paytmmoney.ir_users
     where upper(status) in ( 'ACTIVE','DORMANT','TO_BE_DORMANT') 
     And financial_product = 'EQUITY'
     AND sub_product = 'CASH'
    
) b
on a.user_id = b.user_id
where b.user_id is null

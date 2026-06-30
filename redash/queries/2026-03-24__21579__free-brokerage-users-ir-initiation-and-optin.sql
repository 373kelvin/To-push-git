-- Redash query export
-- id: 21579
-- name: Free brokerage users IR Initiation and Optin
-- created_at: 2026-03-24T07:23:02.057Z
-- updated_at: 2026-03-24T07:23:57.750Z
-- tags: (none)
-- categories: onboarding, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT 
    distinct b.user_id,
    
    DATE(opt_in_date) AS opt_in_date,
    DATE(ir_initiation_date) AS ir_initiation_date
   
FROM analytics_team.user_wise_onboarding a
join analytics_team.free_brokerage_users b
on a.user_id = b.user_id
WHERE ir_ready IS NOT NULL



--select user_id , opt_in_date,ir_initiation_date , ir_ready from (select * from analytics_team.user_wise_onboarding)
--limit 20

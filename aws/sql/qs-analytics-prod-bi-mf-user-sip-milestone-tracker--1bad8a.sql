-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_user_sip_milestone_tracker
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_user_sip_milestone_tracker
-- fetched_at: 2026-06-30 04:18:52
--
-- create table analytics_team.mf_user_sip_milestone_tracker as 

truncate table analytics_team.mf_user_sip_milestone_tracker;

insert into analytics_team.mf_user_sip_milestone_tracker

select  distinct a.user_id::varchar,
        id as sip_id,
        scheme_name,
        amc_code,
        sip_frequency ,
        sip_start_date,
        status,
        amount,
        transactions as installments
from
mf_transaction.mf_user_sip as a
left JOIN
(select  pm_user_id::varchar as user_id,mf_sip_entity,count(*) as transactions
from     mf_transaction.mf_transaction
where    pm_transaction_type   = 'PURCHASE'
and      pm_transaction_status = 'SUCCESS'
and      pm_payment_status    IN ('PAYMENTDONE', 'PAYMENT_SUCCESS')
group by 1,2
) as b
on a.user_id=b.user_id and a.id = b.mf_sip_entity 
where status = 'ACTIVE'

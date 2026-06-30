-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics-prod-bi-pmla102cohort
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics-prod-bi-pmla102cohort
-- fetched_at: 2026-06-30 04:53:49
--
truncate table analytics_team.pmla102cohort;

insert into analytics_team.pmla102cohort
select a.user_id,
case when a.eq_opt_in > c.created_at and (eq_opt_in<mf_verified or mf_verified is null) then '1. Existing Internal User - Opted in before MF Verification'
     when a.eq_opt_in > c.created_at and eq_opt_in > mf_verified then '2. Existing Internal User - Opted in after MF Verification'
     when (a.eq_opt_in < c.created_at  or c.created_at is null) and b.initial_cvl_actual_status = 'KN' then '3. New User Existing KYC'
     when (a.eq_opt_in < c.created_at  or c.created_at is null) and b.initial_cvl_actual_status != 'KN' then '4. New User New KYC'
     else 'IR_Not_Initiated'
end as user_type,
date(opt_in_date) as opt_in_date,
date(ir_initiation_date) as ir_initiation_date,
date(all_docs_submitted) as all_docs_submitted,
date(all_docs_verfied) as all_docs_verified,
date(esign_date) as esign_date,
date(ir_ready) as ir_ready,
date(funds_add_date) as funds_add_date,
date(first_trade_date) as first_trade_date

from    

(select user_id, created_at as eq_opt_in from mf_paytmmoney.user_onboarding_journey --eq_opt_in
where financial_product='EQUITY' and onboarding_step='SUBSCRIPTION_FEE')a

left join

mf_kyc.kyc_user_thirdparty_verification b
on a.user_id = b.user_id

left join 

mf_paytmmoney.user_readiness_status c --c.created_at -> MF IR initaited
on a.user_id = c.customer_id

left join
(select customer_id,
is_investment_ready_updated_at as mf_verified,
updated_at
from mf_paytmmoney.user_readiness_status
where is_investment_ready = 2)d
on a.user_id = d.customer_id

left join 

analytics_team.user_wise_onboarding e
on a.user_id = e.user_id;

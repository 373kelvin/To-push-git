-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_wise_onboarding_part_2
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_wise_onboarding_part_2
-- fetched_at: 2026-06-30 04:30:02
--
---user_wise_onboarding part-2---
INSERT INTO analytics_team.user_wise_onboarding 

-- select count(*) from user_wise_onboarding
-- union all
-- select count(*) from user_wise_onboarding_temp_new

(SELECT 
       stage.user_id,
       stage.enc_mobile_number,
       stage.opt_in_date,
       stage.IR_initiation_date,
       stage.All_docs_submitted,
       stage.All_docs_verfied,
       stage.pan_verified_date,
       stage.aadhar_varified_date,
       stage.IR_ready,
       stage.fo_ir_ready,
       stage.esign_date,
       stage.funds_add_date,
       stage.first_trade_date,
       stage.eq_first_trade_date,
       stage.fo_first_trade_date,
       stage.first_mf_transacted,
       --(case when date(stage.first_mf_transacted) is not null then date(stage.first_mf_transacted) else null end) as first_mf_transacted,
       stage.source,
       stage.onboarded_source,
       stage.status,
       stage.channel
FROM analytics_team.user_wise_onboarding_temp_new AS stage
LEFT JOIN 
analytics_team.user_wise_onboarding AS target 
ON stage.user_id = target.user_id
WHERE target.user_id IS NULL)

;

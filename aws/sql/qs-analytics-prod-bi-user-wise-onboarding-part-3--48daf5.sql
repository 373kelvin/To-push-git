-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_wise_onboarding_part_3
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_wise_onboarding_part_3
-- fetched_at: 2026-06-30 04:30:08
--
---user_wise_onboarding part-3---
UPDATE analytics_team.user_wise_onboarding
SET 
    IR_initiation_date = T2.IR_initiation_date,
    All_docs_submitted = T2.All_docs_submitted,
    All_docs_verfied = T2.All_docs_verfied,
    pan_verified_date = T2.pan_verified_date,
    aadhar_verified_date = T2.aadhar_varified_date,
    IR_ready = T2.IR_ready,
    fo_ir_ready = T2.fo_ir_ready,
    esign_date = T2.esign_date,
    funds_add_date = T2.funds_add_date,
    first_trade_date = T2.first_trade_date,
    eq_first_trade_date = T2.eq_first_trade_date,
    fo_first_trade_date = T2.fo_first_trade_date,
    first_mf_transacted = T2.first_mf_transacted,
    
    SOURCE = T2.source,
    onboarded_source = T2.onboarded_source,
    status = T2.status,
    channel = T2.channel
FROM analytics_team.user_wise_onboarding T1
JOIN
  (SELECT 
          user_id,
          
          opt_in_date,
          IR_initiation_date,
          All_docs_submitted,
          All_docs_verfied,
          pan_verified_date,
          aadhar_varified_date,
          
          IR_ready,
          fo_ir_ready,
          esign_date,
          funds_add_date,
          first_trade_date,
          eq_first_trade_date,
          fo_first_trade_date,
          first_mf_transacted,
          
          
          SOURCE,
          onboarded_source,
          status,
          channel
   FROM analytics_team.user_wise_onboarding_temp_new) T2 ON T1.user_id = T2.user_id
WHERE (T1.IR_initiation_date != T2.IR_initiation_date
       OR T1.All_docs_submitted != T2.All_docs_submitted
       OR T1.All_docs_verfied != T2.All_docs_verfied
       OR T1.pan_verified_date != T2.pan_verified_date
       OR T1.aadhar_verified_date != T2.aadhar_varified_date
       
       OR T1.IR_ready != T2.IR_ready
       OR T1.fo_ir_ready != T2.fo_ir_ready
       OR T1.esign_date = T2.esign_date
       OR T1.funds_add_date != T2.funds_add_date
       OR T1.first_trade_date != T2.first_trade_date
       OR T1.eq_first_trade_date != T2.eq_first_trade_date
       OR T1.fo_first_trade_date != T2.fo_first_trade_date
       OR T1.first_mf_transacted != T2.first_mf_transacted
       
       
       OR T1.source != T2.source
       OR T1.onboarded_source != T2.onboarded_source
       OR T1.status != T2.status
       OR T1.channel != T2.channel
       
       OR T1.IR_initiation_date IS NULL
       OR T1.All_docs_submitted IS NULL
       OR T1.All_docs_verfied IS NULL
       OR T1.pan_verified_date IS NULL
       OR T1.aadhar_verified_date IS NULL
       
       
       OR T1.IR_ready IS NULL
       OR T1.fo_ir_ready is NULL
       OR T1.esign_date IS NULL
       OR T1.funds_add_date IS NULL
       OR T1.first_trade_date IS NULL
       OR T1.eq_first_trade_date IS NULL
       OR T1.fo_first_trade_date IS NULL
       OR T1.first_mf_transacted IS NULL
       
       
       OR T1.source IS NULL
       OR T1.onboarded_source IS NULL
       OR T1.status IS NULL
       OR T1.channel is NULL);

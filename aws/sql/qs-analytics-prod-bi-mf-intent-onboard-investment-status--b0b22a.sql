-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_intent_onboard_investment_status
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_intent_onboard_investment_status
-- fetched_at: 2026-06-30 04:17:02
--
-- create table  analytics_team.mf_intent_onboard_investment_status as 

truncate table analytics_team.mf_intent_onboard_investment_status;

insert into analytics_team.mf_intent_onboard_investment_status 

WITH mf_intent AS (
  SELECT DISTINCT user_id::VARCHAR AS user_id
  FROM mf_paytmmoney.user_onboarding_workflow_mapping
  WHERE intent = 1
),

mf_ir_users AS (
  SELECT 
    user_id::VARCHAR AS user_id,
    MAX(readiness_date::date) AS mf_ir_date
  FROM mf_paytmmoney.ir_users
  WHERE financial_product = 'MUTUAL_FUND'
    AND status = 'ACTIVE'
    AND readiness_date IS NOT NULL
  GROUP BY user_id
),

sip_txn AS (
  SELECT 
    pm_user_id::VARCHAR AS user_id,
    MAX(transaction_date) AS last_sip_investment_date
  FROM mf_transaction.mf_transaction
  WHERE pm_transaction_type = 'PURCHASE'
    AND pm_transaction_status = 'SUCCESS'
    AND pm_payment_status IN ('PAYMENTDONE', 'PAYMENT_SUCCESS')
    AND pm_investment_type = 'SIP'
  GROUP BY pm_user_id
),

lumpsum_txn AS (
  SELECT 
    pm_user_id::VARCHAR AS user_id,
    MAX(transaction_date) AS last_lumpsum_investment_date
  FROM mf_transaction.mf_transaction
  WHERE pm_transaction_type = 'PURCHASE'
    AND pm_transaction_status = 'SUCCESS'
    AND pm_payment_status IN ('PAYMENTDONE', 'PAYMENT_SUCCESS')
    AND pm_investment_type = 'LUMPSUM'
  GROUP BY pm_user_id
)

SELECT 
  m.user_id,
  ir.mf_ir_date,

  -- SIP flags and dates
  CASE WHEN s.user_id IS NOT NULL THEN 'Y' ELSE 'N' END AS sip_investment_done,
  s.last_sip_investment_date,
  DATEDIFF(day, s.last_sip_investment_date, CURRENT_DATE) AS days_since_last_sip,

  -- Lumpsum flags and dates
  CASE WHEN l.user_id IS NOT NULL THEN 'Y' ELSE 'N' END AS lumpsum_investment_done,
  l.last_lumpsum_investment_date,
  DATEDIFF(day, l.last_lumpsum_investment_date, CURRENT_DATE) AS days_since_last_lumpsum,

  -- Days since IR readiness
  DATEDIFF(day, ir.mf_ir_date, CURRENT_DATE) AS days_since_ir

FROM mf_intent m
LEFT JOIN mf_ir_users ir ON m.user_id = ir.user_id
LEFT JOIN sip_txn s ON m.user_id = s.user_id
LEFT JOIN lumpsum_txn l ON m.user_id = l.user_id;

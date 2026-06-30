-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-cancelled_mf_sip_3_days
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-cancelled_mf_sip_3_days
-- fetched_at: 2026-06-30 04:59:59
--
truncate table analytics_team.cancelled_mf_sip_3_days;

insert into analytics_team.cancelled_mf_sip_3_days


-- Step 1: Get SIP cancellation details from yesterday
WITH cancelled_sips AS (
  SELECT 
    t.user_id,
    DATE(c.created_date) AS cancelled_at,
    t.id AS sip_id,
    t.scheme_name,
    t.amount,
    t.amc_code
  FROM mf_transaction.mf_user_sip t
  JOIN mf_transaction.deleted_user_sip c
    ON t.id = c.internal_ref_num
  WHERE t.status = 'DELETED'
    AND DATE(c.created_date) = CURRENT_DATE - INTERVAL '3 day'
),

-- Step 2: Filter users who cancelled only one SIP
only_one_cancel AS (
  SELECT user_id
  FROM cancelled_sips
  GROUP BY user_id
  HAVING COUNT(*) = 1
),

-- Step 3: Get users who registered a new SIP yesterday
sip_registered_yesterday AS (
  SELECT DISTINCT pm_user_id AS user_id
  FROM mf_transaction.mf_transaction
  WHERE pm_investment_type = 'SIP'
    AND bse_sip_date IS NULL
    AND pm_payment_status = 'PAYMENTDONE'
    AND DATE(transaction_date) >= CURRENT_DATE - INTERVAL '3 day'
)

-- Step 4: Final output - only users with 1 cancelled SIP and no re-registration
SELECT 
  c.user_id,
  1 AS sip_count,
  c.cancelled_at,
  c.scheme_name,
  c.amc_code,
  c.amount,
  DATEADD(MINUTE, 330, GETDATE()) as Updated_AT
FROM cancelled_sips c
JOIN only_one_cancel o ON c.user_id = o.user_id
LEFT JOIN sip_registered_yesterday r ON c.user_id = r.user_id
WHERE r.user_id IS NULL

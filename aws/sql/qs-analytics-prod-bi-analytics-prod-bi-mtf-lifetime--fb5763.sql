-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics-prod-bi-mtf_lifetime
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics-prod-bi-mtf_lifetime
-- fetched_at: 2026-06-30 04:52:53
--
TRUNCATE TABLE analytics_team.mtf_lifetime;
INSERT INTO
  analytics_team.mtf_lifetime
SELECT 
    a.user_id, 
  CASE 
    WHEN mtf_ir_ready IS NOT NULL THEN 1 
    ELSE 0 
  END AS mtf_ir_ready
FROM (
  SELECT user_id 
  FROM analytics_team.ever_traded_users_behavoiour4 
) AS a
LEFT JOIN (
  SELECT user_id, MIN(readiness_date) AS mtf_ir_ready 
  FROM mf_paytmmoney.ir_users
  WHERE financial_product = 'EQUITY'
    AND status = 'ACTIVE'
    AND sub_product = 'MTF'
  GROUP BY user_id
) AS b
ON a.user_id = b.user_id
order by
  a.user_id;

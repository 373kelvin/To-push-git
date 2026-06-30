-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics-prod-bi-ipo_appiled_today
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics-prod-bi-ipo_appiled_today
-- fetched_at: 2026-06-30 04:51:57
--
truncate table  analytics_team.ipo_appiled_today;
 INSERT INTO
  analytics_team.ipo_appiled_today
 SELECT
  a.user_id,
  b.ipo_id,
  CASE
    WHEN b.created_at::date = CURRENT_DATE::date THEN 1
    ELSE 0
  END AS ipo_appiled_today
FROM
  (
    SELECT
      user_id
    FROM
      analytics_team.ever_traded_users_behavoiour4
  ) AS a
  LEFT JOIN ( SELECT   
        customer_id::varchar AS user_id,ipo_id,created_at
    FROM ipo_data.ipo_application 
 where application_status IN (
          'PAYMENT_FAILED', 
          'PAYMENT_SUCCESS', 
          'SUBMITTED', 
          'VERIFIED')) AS b ON a.user_id = b.user_id
order by
  a.user_id;

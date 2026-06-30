-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics-prod-bi-pledged_today
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics-prod-bi-pledged_today
-- fetched_at: 2026-06-30 04:53:21
--
TRUNCATE table analytics_team.pledged_today;
INSERT INTO analytics_team.pledged_today
SELECT
  a.user_id,
  MAX(
    CASE 
      WHEN DATE(b.created_time) = CURRENT_DATE THEN 1
      ELSE 0
    END
  ) AS pledged_today
FROM
  analytics_team.ever_traded_users_behavoiour4 a
LEFT JOIN (
  SELECT
    client_id AS user_id,
    created_time
  FROM
    eq_fo_margin_pledge.PLEDGE_REQUEST
  WHERE
    internal_status = 7
) b ON a.user_id = b.user_id
GROUP BY
  a.user_id
ORDER BY
  a.user_id;

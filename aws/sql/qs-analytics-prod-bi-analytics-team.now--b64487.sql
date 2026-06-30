-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics_team.now
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics_team.now
-- fetched_at: 2026-06-30 04:56:37
--
-- =============================================================================
-- Scheduled job: Update analytics_team.now without TRUNCATE
-- =============================================================================

BEGIN;

DELETE FROM analytics_team.now; commit;
begin;
INSERT INTO analytics_team.now
SELECT GETDATE() AS current_timestamp;

COMMIT;

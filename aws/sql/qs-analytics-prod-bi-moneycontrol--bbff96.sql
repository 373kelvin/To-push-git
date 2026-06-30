-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-MoneyControl
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-MoneyControl
-- fetched_at: 2026-06-30 04:43:13
--
truncate analytics_team.moneycontrol;
insert into analytics_team.moneycontrol
select distinct customer_user_id as user_id,date(event_time) as event_time,campaign,media_source,event_name from scylla.appsflyer_push_events
where media_source='Mini' and event_name='af_bk_login'

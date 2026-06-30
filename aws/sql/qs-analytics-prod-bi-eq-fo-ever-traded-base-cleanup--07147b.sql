-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-eq_fo_ever_traded_base-cleanup
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-eq_fo_ever_traded_base-cleanup
-- fetched_at: 2026-06-30 05:04:19
--
truncate table analytics_team.eq_fo_ever_traded_base;

insert into analytics_team.eq_fo_ever_traded_base
select distinct client_id
from   eq_summary.order_summary
where  traded_qty > 0
and    status = 'Traded';

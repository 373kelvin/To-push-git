-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mis_data_prep
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mis_data_prep
-- fetched_at: 2026-06-30 04:18:59
--
truncate table analytics_team.mis_db1;

insert into analytics_team.mis_db1
(select a.*, lmtd, (current_m * last_m)/lmtd as current_m_projected from

(select * from analytics_team.mis_data_prep) a

full join

(select * from analytics_team.mis_data_prep_lmtd) b on a.parameter = b.parameter

order by sno)

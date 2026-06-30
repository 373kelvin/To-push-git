-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-table_creation_ultra-traders
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-table_creation_ultra-traders
-- fetched_at: 2026-06-30 04:25:22
--
drop table analytics_team.ultra_traders;
create table analytics_team.ultra_traders
as
select distinct client_id as ultra_traders
from
(SELECT client_id, TO_CHAR(good_till_days_date, 'mm-yyyy') ordering_months, COUNT(DISTINCT exch_order_no) AS month_orders
FROM EQ_SUMMARY.ORDER_SUMMARY WHERE STATUS = 'Traded' and segment = 'D' AND TRADED_QTY >= 1 GROUP BY 1,2) a
where month_orders >= 500;

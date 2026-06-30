-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-IPO_mandate_approval_pending
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-IPO_mandate_approval_pending
-- fetched_at: 2026-06-30 04:39:25
--
-- create table analytics_team.ipo_mandate_approval_ending as ()

truncate table analytics_team.ipo_mandate_approval_ending;
insert into analytics_team.ipo_mandate_approval_ending 

select    (b.bidding_start_date) as open_date, 
          (b.bidding_end_date) as closed_date,
          customer_id::varchar as user_id,
          a.client_name::varchar as user_name,
          b.name as IPO_NAME,
          a.application_status,
          current_date as updated_at
from      ipo_data.ipo_application as a
LEFT JOIN ipo_data.ipo_master      as b  ON a.symbol=b.symbol
where     a.application_status IN ('SUBMITTED','VERIFIED')  -- IPO applied but mandate is not approved

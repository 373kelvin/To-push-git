-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-eq_fo_ever_traded_base-append
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-eq_fo_ever_traded_base-append
-- fetched_at: 2026-06-30 05:03:51
--
insert into analytics_team.eq_fo_ever_traded_base
select distinct client_id
from   ( select  eq_client_id as client_id from eq_oms.eq_orders         where  eq_total_traded_qty > 0 and eq_cf_flag  != '-1' and  eq_msg_code = '2222' union all
         select drv_client_id as client_id from eq_oms.drv_orders        where drv_total_traded_qty > 0 and drv_cf_flag != '-1' and drv_msg_code = '2222' 
      ) as a
where    client_id not in (select client_id from analytics_team.eq_fo_ever_traded_base)

-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics-prod-bi-sip_order_today
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics-prod-bi-sip_order_today
-- fetched_at: 2026-06-30 04:54:17
--
truncate table analytics_team.sip_order_today;
insert into
  analytics_team.sip_order_today (
select client_id as user_id, enc_first_name, enc_last_name, symbol_name as stock_name from
(select a.*,symbol_name,enc_first_name, enc_last_name from 
(select sip_id,client_id, paytm_scrip_id, frequency, sip_day, sip_date, invest_type, created_at from
(select sip_id,client_id, paytm_scrip_id, frequency, sip_day, sip_date, invest_type, created_at,
row_number() over(partition by client_id, paytm_scrip_id order by created_at asc ) as rnk
from  eq_fo.sip_instruction)
where rnk=1 and date(created_at) =date(current_date)) a
left join

(select distinct user_id from 
(
        SELECT distinct user_id,status,  row_number() over(partition by user_id order by created_at desc) as rnk
        FROM pm_mandates.mandate_entity 
        WHERE client_origin = 22 
          AND mandate_sub_type = 'UPI'
          AND is_delete = 0 
          AND bank_id IS NOT NULL
    )
where rnk=1 and status='SUCCESS'
) b
on a.client_id=b.user_id

left join
(select id, symbol_name from 
(select id, symbol_name from  bodatadb.equity_scrip_master)
union all
(select distinct id, symbol_name from bodatadb.etf_scrip_master)
union all
(select distinct id, symbol_name from bodatadb.reit_scrip_master)
union all
(select distinct id, symbol_name from bodatadb.invit_scrip_master)
union all
(select distinct id, symbol_name from bodatadb.bond_scrip_master)
) c
on a.paytm_scrip_id=c.id
left join (select user_id, enc_first_name, enc_last_name from mf_kyc.kyc_user_details) as d on a.client_id=d.user_id
where b.user_id is null))

-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-amo_pending_orders_t_value
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-amo_pending_orders_t_value
-- fetched_at: 2026-06-30 04:50:03
--
truncate table analytics_team.amo_pending_orders_t_value;
insert into
  analytics_team.amo_pending_orders_total(
select a.user_id, enc_first_name,enc_last_name,
sum(eq_total_qty * (CASE WHEN eq_order_price::int = 0 THEN clspric ELSE eq_order_price END)) as total_order_value
from
(select a.*,b.* from 
(select * 
from
(SELECT eq_client_id as user_id, eq_order_no, eq_internal_entry_date,eq_custom_symbol as custom_symbol ,eq_ord_status,eq_exch_id,
date(eq_good_till_date) as good_till_date, eq_symbol as symbol,eq_total_qty,eq_order_price,
Rank() over(partition by eq_client_id,eq_order_no order by eq_internal_entry_date desc) as rnk
FROM eq_mo_oms.eq_orders
WHERE eq_order_gen_type = 'AMO'
AND eq_internal_entry_date > (CURRENT_DATE - INTERVAL '1 day') + INTERVAL '15:30:30' 
AND eq_internal_entry_date <  (CURRENT_DATE) + INTERVAL '07:00:00'
AND lower(eq_order_type) in ('sl','slm')
)
where rnk = 1 and eq_ord_status = 'C') as a
left join 
(select traddt,tckrsymb,clspric,src from analytics_team.bhav_copy_eod) as b on a.symbol = b.tckrsymb and a.eq_exch_id = b.src) as a
left join (select user_id, enc_first_name, enc_last_name from mf_kyc.kyc_user_details) as c on a.user_id = c.user_id
group by 1,2,3
having total_order_value is not null)

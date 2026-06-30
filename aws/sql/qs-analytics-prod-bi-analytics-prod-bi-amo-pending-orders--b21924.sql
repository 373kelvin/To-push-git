-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics-prod-bi-amo_pending_orders
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics-prod-bi-amo_pending_orders
-- fetched_at: 2026-06-30 04:51:29
--
TRUNCATE table analytics_team.amo_pending_orders;

INSERT INTO analytics_team.amo_pending_orders 
(select distinct a.client_id, b.enc_first_name,b.enc_last_name,symbol as stock_name, date(current_date) as cur_date, 
CASE
        WHEN EXTRACT(DOW FROM CURRENT_DATE) = 1 THEN  -- 1 = Monday
            (CURRENT_DATE - INTERVAL '3 day')  -- Friday 3:30 PM
        ELSE
            (CURRENT_DATE - INTERVAL '1 day')  -- Yesterday 3:30 PM
    END as last_market_date from
(select client_id,entry_date,symbol, rank() over(partition by client_id order by entry_date desc) as rnk from
((select distinct a.eq_client_id as client_id,eq_internal_entry_date as entry_date,eq_custom_symbol as symbol, order_status from 
(select  eq_client_id, eq_internal_entry_date,eq_msg_code, eq_order_no,eq_custom_symbol, eq_good_till_date
          from    eq_mo_oms.eq_orders
          where   eq_msg_code = 5112 ) a
          left join
          (select  eq_client_id,eq_msg_code as traded_code,eq_order_no
          from    eq_mo_oms.eq_orders
          where   eq_msg_code = 2222 ) b
          on a.eq_client_id=b.eq_client_id and a.eq_order_no=b.eq_order_no
          left join
          (select eq_client_id, eq_order_no,
sum(case when eq_ord_status='C' then eq_total_qty end) as Pending_qty,
sum(case when eq_ord_status='T' then eq_total_qty end) as Traded_qty,
sum(case when eq_ord_status='R' then eq_total_qty end) as Rejected_qty,
sum(case when eq_ord_status='D' then eq_total_qty end) as declined_qty,
(case when Rejected_qty>0 then 'Rejected'
     when declined_qty>0 then 'Declined'
      when Traded_qty>0 then 'Traded'
     when isnull(Rejected_qty,0)=0 and isnull(declined_qty,0)=0 and isnull(Traded_qty,0)::int=0 and isnull(Pending_qty,0)>0 then 'Pending' else 'NA' end) as order_status
from
(select distinct eq_client_id,eq_order_no,eq_ord_status,eq_total_qty from eq_mo_oms.eq_orders)
group by 1,2
) c
on a.eq_client_id::varchar=c.eq_client_id::varchar and a.eq_order_no::varchar=c.eq_order_no::varchar
          
left join

(
select * from
(select  eq_order_no,
        eq_client_id,
        eq_reason_description,
        ROW_NUMBER() OVER(partition by eq_order_no order by eq_serial_no DESC) as rnk
from    eq_mo_oms.eq_orders
where eq_reason_description IS NOT NULL
)
where rnk = 1
) d
on a.eq_client_id::varchar=c.eq_client_id::varchar and a.eq_order_no::varchar=d.eq_order_no::varchar


          
          
          --where b.traded_code is null
          )
          
          
          
          
          
          union all
(select distinct a.drv_client_id as client_id ,drv_internal_entry_date as entry_date,drv_custom_symbol as symbol, order_status   from 
(select  drv_client_id, drv_internal_entry_date,drv_msg_code, drv_order_no,drv_custom_symbol, drv_good_till_date
          from    eq_mo_oms.drv_orders
          where   drv_msg_code = 5112 ) a
          left join
          (select  drv_client_id,drv_msg_code as traded_code,drv_order_no
          from    eq_mo_oms.drv_orders
          where   drv_msg_code = 2222 ) b
          on a.drv_client_id=b.drv_client_id and a.drv_order_no=b.drv_order_no
          
          left join
          (select drv_client_id, drv_order_no,
sum(case when drv_status='C' then drv_total_qty end) as Pending_qty,
sum(case when drv_status='T' then drv_total_qty end) as Traded_qty,
sum(case when drv_status='R' then drv_total_qty end) as Rejected_qty,
sum(case when drv_status='D' then drv_total_qty end) as declined_qty,
(case when Rejected_qty>0 then 'Rejected'
     when declined_qty>0 then 'Declined'
      when Traded_qty>0 then 'Traded'
     when isnull(Rejected_qty,0)=0 and isnull(declined_qty,0)=0 and isnull(Traded_qty,0)::int=0 and isnull(Pending_qty,0)>0 then 'Pending' else 'NA' end) as order_status
from
(select distinct drv_client_id,drv_order_no,drv_status,drv_total_qty from eq_mo_oms.drv_orders)
group by 1,2
) c
on a.drv_client_id=c.drv_client_id and a.drv_order_no=c.drv_order_no

left join
(
select * from
(select  drv_order_no,
        drv_client_id,
        drv_reason_description,
        ROW_NUMBER() OVER(partition by drv_order_no order by drv_serial_no DESC) as rnk
from    eq_mo_oms.drv_orders
where drv_reason_description IS NOT NULL
)
where rnk = 1
) d
on a.drv_client_id=d.drv_client_id and a.drv_order_no=d.drv_order_no
          --where b.traded_code is null
          )) where order_status = 'Pending') as a

left join

(select user_id,
enc_first_name,
enc_last_name from mf_kyc.kyc_user_details) as b on a.client_id = b.user_id

where a.rnk = 1)

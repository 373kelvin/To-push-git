-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-rs_omne_latest_order_cash_fno
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-rs_omne_latest_order_cash_fno
-- fetched_at: 2026-06-30 04:24:25
--
truncate table analytics_team.rs_omne_latest_order_cash_fno;
insert into analytics_team.rs_omne_latest_order_cash_fno
with cte as (
select   eq_client_id::varchar as client_id
       , eq_order_no::varchar  as order_no
       , eq_custom_symbol    as symbol
       , max(eq_internal_entry_date) as order_date
       , sum(case when eq_ord_status = 'D' then  eq_total_qty else 0 end) as decline
       , sum(case when eq_ord_status = 'C' then  eq_total_qty else 0 end) as limits
       , sum(case when eq_ord_status = 'T' then  eq_total_qty else 0 end) as traded
       , sum(case when eq_ord_status = 'R' then  eq_total_qty else 0 end) as failed
       , sum(eq_total_traded_qty) as traded_qty
from    (select distinct eq_client_id, eq_order_no, eq_total_qty, eq_total_traded_qty, eq_ord_status, eq_symbol, eq_internal_entry_date,eq_custom_symbol
         from   eq_oms.eq_orders where eq_order_type not in (3,4))
group by 1, 2, 3
having   traded_qty = 0 and decline = 0 and traded = 0 and failed = 0 and limits > 0

union all

select   drv_client_id::varchar as client_id
       , drv_order_no::varchar  as order_no
       , drv_custom_symbol as symbol
       , max(drv_internal_entry_date) as drv_internal_entry_date
       , sum(case when drv_status = 'D' then  drv_total_qty else 0 end) as decline
       , sum(case when drv_status = 'C' then  drv_total_qty else 0 end) as limits
       , sum(case when drv_status = 'T' then  drv_total_qty else 0 end) as traded
       , sum(case when drv_status = 'R' then  drv_total_qty else 0 end) as failed
       , sum(drv_total_traded_qty) as traded_qty
from    (select distinct drv_client_id, drv_order_no, drv_total_qty, drv_total_traded_qty, drv_status, drv_symbol, drv_internal_entry_date,drv_custom_symbol
         from   eq_oms.drv_orders where drv_order_type not in (3,4))
group by 1, 2, 3
having   traded_qty = 0 and decline = 0 and traded = 0 and failed = 0 and limits > 0

union all

select   eq_client_id::varchar  as client_id
       , eq_order_no::varchar   as order_no
       , eq_custom_symbol    as symbol
       , max(eq_internal_entry_date) as order_date
       , sum(case when eq_ord_status = 'D' then  eq_total_qty else 0 end) as decline
       , sum(case when eq_ord_status = 'C' then  eq_total_qty else 0 end) as limits
       , sum(case when eq_ord_status = 'T' then  eq_total_qty else 0 end) as traded
       , sum(case when eq_ord_status = 'R' then  eq_total_qty else 0 end) as failed
       , sum(eq_total_traded_qty) as traded_qty
from    (select distinct eq_client_id, eq_order_no, eq_total_qty, eq_total_traded_qty, eq_ord_status, eq_symbol, eq_internal_entry_date,eq_custom_symbol
         from   eq_mo_oms.eq_orders where eq_order_type not in (3,4))
group by 1, 2, 3
having   traded_qty = 0 and decline = 0 and traded = 0 and failed = 0 and limits > 0

union all

select   drv_client_id::varchar as client_id
       , drv_order_no::varchar  as order_no
       , drv_custom_symbol as symbol
       , max(drv_internal_entry_date) as drv_internal_entry_date
       , sum(case when drv_status = 'D' then  drv_total_qty else 0 end) as decline
       , sum(case when drv_status = 'C' then  drv_total_qty else 0 end) as limits
       , sum(case when drv_status = 'T' then  drv_total_qty else 0 end) as traded
       , sum(case when drv_status = 'R' then  drv_total_qty else 0 end) as failed
       , sum(drv_total_traded_qty) as traded_qty
from    (select distinct drv_client_id, drv_order_no, drv_total_qty, drv_total_traded_qty, drv_status, drv_symbol, drv_internal_entry_date,drv_custom_symbol
         from   eq_mo_oms.drv_orders where drv_order_type not in (3,4))
group by 1, 2, 3
having   traded_qty = 0 and decline = 0 and traded = 0 and failed = 0 and limits > 0
)

select    a.client_id, 
          b.enc_first_name, 
          b.enc_last_name,
          a.order_date,
          a.symbol,
          current_date as updated_at
from    ( select  *, row_number() over (partition by client_id order by order_date desc) as rn
          from    cte
          where   1=1
          qualify rn = 1
        ) as a
          left join
        ( select distinct user_id::varchar as user_id, enc_first_name, enc_last_name
          from   mf_kyc.kyc_user_details
        ) as b
          on a.client_id = b.user_id
order by  4 desc

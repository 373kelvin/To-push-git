-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mv_user_sip_details_1
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mv_user_sip_details_1
-- fetched_at: 2026-06-30 04:41:53
--
truncate table analytics_team.mv_user_sip_details;

insert into analytics_team.mv_user_sip_details(
select * from

(with upi_mandate_cte as
(select distinct user_id from 
(
        SELECT distinct user_id,status,  row_number() over(partition by user_id order by created_at desc) as rnk
        FROM pm_mandates.mandate_entity 
        WHERE client_origin = 22 
          AND mandate_sub_type = 'UPI'
          AND is_delete = 0 
          AND bank_id IS NOT NULL
    )
where rnk=1 and status='SUCCESS')


select coalesce(a.client_id, b.client_id, c.client_id, d.client_id) as user_id, 
       active_sip, placed_sip_today, failed_order_today, upcoming_sip, 
       upcoming_sip_due_date, upcoming_sip_order_value,
       case when user_id in (select user_id from upi_mandate_cte) then 1 else 0 end as upi_mandate
from
(select client_id, custom_symbol as active_sip from
(select client_id, custom_symbol,
        row_number() over (partition by client_id order by sip_inst_date desc) as rnk
from analytics_team.vw_stock_sip_order_summary
where sip_inst_status = 'ACTIVE')
where rnk = 1) a

full join

(select client_id, custom_symbol as placed_sip_today from
(select client_id, custom_symbol,
        row_number() over (partition by client_id order by sip_inst_date desc) as rnk
from analytics_team.vw_stock_sip_order_summary
where sip_inst_status = 'ACTIVE' and date(sip_inst_date) = date(getdate()))
where rnk = 1) b on a.client_id = b.client_id

full join

(select eq_client_id as client_id, eq_custom_symbol as failed_order_today from
(select eq_client_id, eq_custom_symbol, row_number() over (partition by eq_client_id order by eq_created_time desc) as rnk
 from eq_mo_oms.eq_orders where eq_remarks1 = 'system-sip' and date(eq_good_till_date) = date(getdate())
 and eq_ac_ord_status in ('rejected', 'cancelled')
) where rnk = 1) c on a.client_id = c.client_id

full join

(select client_id, upcoming_sip, upcoming_sip_due_date,
case when sip_inst_amt is not null then sip_inst_amt
     when sip_inst_qty is not null then (sip_inst_qty * coalesce(nse_clspric, bse_clspric))
end as upcoming_sip_order_value
from
(
(select client_id, custom_symbol as upcoming_sip, next_sip_due_date as upcoming_sip_due_date, sip_inst_amt, sip_inst_qty, paytm_scrip_id
from
(select client_id, custom_symbol, 
case 
when sip_day is not null then (DATE(CURRENT_DATE) +
    COALESCE(NULLIF(MOD((
        (CASE sip_day
            WHEN 'SUNDAY' THEN 0 WHEN 'MONDAY' THEN 1 WHEN 'TUESDAY' THEN 2
            WHEN 'WEDNESDAY' THEN 3 WHEN 'THURSDAY' THEN 4 WHEN 'FRIDAY' THEN 5
            WHEN 'SATURDAY' THEN 6
        END)
        - EXTRACT(DOW FROM CURRENT_DATE) + 7
    ), 7), 0), 7) * INTERVAL '1 day')::date 
when sip_date is not null then 
case when sip_date > extract(day from current_date) then (date(to_char(current_date, 'YYYY-MM') || '-' || sip_date::varchar))
     when sip_date <= extract(day from current_date) then (date(to_char(current_date + interval '1 month', 'YYYY-MM') || '-' || sip_date::varchar)) end
end as next_sip_due_date, paytm_scrip_id,
row_number() over(partition by client_id order by next_sip_due_date) as rnk,
sip_inst_amt, sip_inst_qty
from analytics_team.vw_stock_sip_order_summary where sip_inst_status = 'ACTIVE' and next_sip_due_date > date(current_date) and order_status = 'Traded')
where rnk = 1) a1

left join

(select distinct id, symbol from 
(select id, symbol from  bodatadb.equity_scrip_master)
union all
(select distinct id, symbol from bodatadb.etf_scrip_master)
union all
(select distinct id, symbol from bodatadb.reit_scrip_master)
union all
(select distinct id, symbol from bodatadb.invit_scrip_master)
union all
(select distinct id, symbol from bodatadb.bond_scrip_master)
) b1 on a1.paytm_scrip_id = b1.id

left join

(select distinct tckrsymb, clspric as nse_clspric from analytics_team.bhav_copy_eod where src = 'NSE') c1 on b1.symbol = c1.tckrsymb

left join

(select distinct tckrsymb, clspric as bse_clspric from analytics_team.bhav_copy_eod where src = 'BSE') c2 on b1.symbol = c2.tckrsymb


)) d on a.client_id = d.client_id

))

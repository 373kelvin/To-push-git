-- Redash query export
-- id: 22352
-- name: Copy of (#22317) MTF DTU - FTD Month Split (EBU)
-- created_at: 2026-05-11T05:45:58.269Z
-- updated_at: 2026-05-11T05:51:08.717Z
-- tags: (none)
-- categories: mtf
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
with dtu_today as (
select client_id
     , sum(orders)   as total_orders
     , sum(turnover) as total_turnover
     , total_turnover / isnull(total_orders, 0) as avg_order_value
     , case when sum(mtf_orders) > 0 then 1 else 0 end as traded_mtf
from   (
select   eq_client_id::varchar as client_id
       , count(distinct eq_exch_order_no) as orders
       , count(distinct case when eq_product_id = 'F' then eq_exch_order_no end) as mtf_orders
       , sum(eq_avg_price * eq_total_qty) as turnover
from     eq_mo_oms.eq_orders
where    eq_total_traded_qty > 0
and      eq_cf_flag != '-1'
and      eq_msg_code = '2222'
and      eq_good_till_date::date = current_date::date
group by 1

union all

select   drv_client_id::varchar as client_id
       , count(distinct drv_exch_order_no) as orders
       , 0 as mtf_orders
       , sum(drv_avg_price * drv_total_qty) as turnover
from     eq_mo_oms.drv_orders
where    drv_total_traded_qty > 0
and      drv_cf_flag != '-1'
and      drv_msg_code = '2222'
and      drv_good_till_date::date = current_date::date
group by 1
) as a
group by 1
),

ftd_base as (
select   client_id::varchar
       , min(good_till_days_date::date) as ftd
       , to_char(ftd, 'yyyy-mm') as ftd_mnth
       , case when ftd_mnth = to_char(add_months(current_date ,   0),'yyyy-mm') then '             M0'
              when ftd_mnth = to_char(add_months(current_date ,  -1),'yyyy-mm') then '            M1'
              when ftd_mnth = to_char(add_months(current_date ,  -2),'yyyy-mm') then '           M2'
              when ftd_mnth = to_char(add_months(current_date ,  -3),'yyyy-mm') then '          M3'
              when ftd_mnth = to_char(add_months(current_date ,  -4),'yyyy-mm') then '         M4'
              when ftd_mnth = to_char(add_months(current_date ,  -5),'yyyy-mm') then '        M5'
              when ftd_mnth = to_char(add_months(current_date ,  -6),'yyyy-mm') then '       M6'
              when ftd_mnth = to_char(add_months(current_date ,  -7),'yyyy-mm') then '      M7'
              when ftd_mnth = to_char(add_months(current_date ,  -8),'yyyy-mm') then '     M8'
              when ftd_mnth = to_char(add_months(current_date ,  -9),'yyyy-mm') then '    M9'
              when ftd_mnth = to_char(add_months(current_date , -10),'yyyy-mm') then '   M10'
              when ftd_mnth = to_char(add_months(current_date , -11),'yyyy-mm') then '  M11'
              when ftd_mnth = to_char(add_months(current_date , -12),'yyyy-mm') 
                or ftd_mnth = to_char(add_months(current_date , -13),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -14),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -15),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -16),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -17),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -18),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -19),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -20),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -21),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -22),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -23),'yyyy-mm') then ' M12-M23'
              else 'M24+'
              end as ftd_m_mnth
from     eq_summary.order_summary
where    traded_qty > 0
group by 1
)

select isnull(ftd_m_mnth, '              D0') as ftd_m_mnth
     , case when total_orders =  1                         then '1'
            when total_orders =  2                         then '2'
            when total_orders >  2 and total_orders <=   5 then '3-5'
            when total_orders >  5 and total_orders <=  10 then '6-10'
            when total_orders > 10 and total_orders <=  50 then '11-50'
            when total_orders > 50 and total_orders <= 100 then '51-100'
            else '>100'
            end as orders_range
     , case when avg_order_value >     0 and avg_order_value <=     50 then '0-50'
            when avg_order_value >    50 and avg_order_value <=    100 then '51-100'
            when avg_order_value >   100 and avg_order_value <=    200 then '101-200'
            when avg_order_value >   200 and avg_order_value <=    500 then '201-500'
            when avg_order_value >   500 and avg_order_value <=   1000 then '501-1000'
            when avg_order_value >  1000 and avg_order_value <=   5000 then '1001-5000'
            when avg_order_value >  5000 and avg_order_value <=  10000 then '5001-10000'
            when avg_order_value > 10000 and avg_order_value <= 100000 then '10001-100000'
            else '>1L'
            end as avg_order_value_range
     , count(a.client_id) as dtu
from   dtu_today as a
                 left join
       ftd_base  as b
                 on a.client_id = b.client_id
where  a.traded_mtf = 1        -- ✅ only MTF traders
group by 1, 2, 3
order by 1, 2, 3;

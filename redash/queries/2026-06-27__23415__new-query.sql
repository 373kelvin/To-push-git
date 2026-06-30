-- Redash query export
-- id: 23415
-- name: New Query
-- created_at: 2026-06-27T14:47:40.095Z
-- updated_at: 2026-06-27T14:47:40.095Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
with mtu_agg as (
    select
        dateadd(hour, 1, date_trunc('hour', traded_time)) as hr,
        count(distinct client_id) as today_traded
    from (
        select 
            eq_client_id::varchar as client_id,
            eq_good_till_date as traded_time
        from eq_mo_oms.eq_orders
        where eq_total_traded_qty > 0
          and eq_cf_flag != '-1'
          and eq_msg_code = '2222'
          and eq_good_till_date::date = current_date

        union all

        select 
            drv_client_id::varchar,
            drv_good_till_date
        from eq_mo_oms.drv_orders
        where drv_total_traded_qty > 0
          and drv_cf_flag != '-1'
          and drv_msg_code = '2222'
          and drv_good_till_date::date = current_date
    ) m
    group by 1
),

activity as (
    select
        dateadd(hour, 1,date_trunc('hour', created_at)) as hr,
        count(distinct user_id::varchar) as activity_count
    from pf_analytics.user_activity_track
    where created_at::date = current_date
    group by 1
),

pre_ir as (
    select
        dateadd(hour, 1,date_trunc('hour', created_time)) as hr,
        count(distinct client_id::varchar) as pre_ir_count
    from eq_fo_charter.hold_orders
    where created_time::date = current_date
    group by 1
)

select
  
coalesce(m.hr, a.hr, p.hr) as hour_bucket,
coalesce(m.today_traded, 0) as today_traded,
coalesce(a.activity_count, 0) as activity_count,
coalesce(p.pre_ir_count, 0) as pre_ir_count
from mtu_agg m
full outer join activity a 
    on m.hr = a.hr
full outer join pre_ir p
    on coalesce(m.hr, a.hr) = p.hr
order by 1;

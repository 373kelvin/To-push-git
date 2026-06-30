-- Redash query export
-- id: 22537
-- name: MTU_user_ids(VNL)
-- created_at: 2026-05-18T05:12:00.040Z
-- updated_at: 2026-05-18T05:12:00.040Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select distinct client_id as MTU_user

from   (
select distinct client_id::varchar as client_id
from   eq_summary.order_summary
where  traded_qty > 0
and    good_till_days_date::date >= to_char(current_date::date, 'yyyy-mm-01')

-- union all

-- select  distinct eq_client_id::varchar as client_id
-- from    eq_oms.eq_orders
-- where   eq_total_traded_qty > 0
-- and     eq_cf_flag != '-1'
-- and     eq_msg_code = '2222'
-- and     eq_good_till_date::date = current_date::date

-- union all

-- select  distinct drv_client_id::varchar as client_id
-- from    eq_oms.drv_orders
-- where   drv_total_traded_qty > 0
-- and     drv_cf_flag != '-1'
-- and     drv_msg_code = '2222'
-- and     drv_good_till_date::date = current_date::date

union all

select   distinct eq_client_id::varchar as client_id
from     eq_mo_oms.eq_orders
where    eq_total_traded_qty > 0
and      eq_cf_flag != '-1'
and      eq_msg_code = '2222'
and      eq_good_till_date::date = current_date::date
group by 1

union all

select   distinct drv_client_id::varchar as client_id
from     eq_mo_oms.drv_orders
where    drv_total_traded_qty > 0
and      drv_cf_flag != '-1'
and      drv_msg_code = '2222'
and      drv_good_till_date::date = current_date::date
group by 1
)

-- Redash query export
-- id: 22557
-- name: DAU User base
-- created_at: 2026-05-19T07:57:19.343Z
-- updated_at: 2026-05-19T08:12:04.199Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with dau as (
    select distinct user_id::varchar as user_id
    from pf_analytics.user_activity_track
    where created_at::date = current_date::date
),

ftd_base as (
    select   client_id::varchar as client_id
           , min(good_till_days_date::date) as ftd
           , to_char(min(good_till_days_date::date), 'yyyy-mm') as ftd_mnth
           , case 
                when to_char(min(good_till_days_date::date), 'yyyy-mm') = to_char(add_months(current_date,   0), 'yyyy-mm') then 'M0'
                when to_char(min(good_till_days_date::date), 'yyyy-mm') = to_char(add_months(current_date,  -1), 'yyyy-mm') then 'M1'
                when to_char(min(good_till_days_date::date), 'yyyy-mm') = to_char(add_months(current_date,  -2), 'yyyy-mm') then 'M2'
                when to_char(min(good_till_days_date::date), 'yyyy-mm') = to_char(add_months(current_date,  -3), 'yyyy-mm') then 'M3'
                when to_char(min(good_till_days_date::date), 'yyyy-mm') = to_char(add_months(current_date,  -4), 'yyyy-mm') then 'M4'
                when to_char(min(good_till_days_date::date), 'yyyy-mm') = to_char(add_months(current_date,  -5), 'yyyy-mm') then 'M5'
                when to_char(min(good_till_days_date::date), 'yyyy-mm') = to_char(add_months(current_date,  -6), 'yyyy-mm') then 'M6'
                when to_char(min(good_till_days_date::date), 'yyyy-mm') = to_char(add_months(current_date,  -7), 'yyyy-mm') then 'M7'
                when to_char(min(good_till_days_date::date), 'yyyy-mm') = to_char(add_months(current_date,  -8), 'yyyy-mm') then 'M8'
                when to_char(min(good_till_days_date::date), 'yyyy-mm') = to_char(add_months(current_date,  -9), 'yyyy-mm') then 'M9'
                when to_char(min(good_till_days_date::date), 'yyyy-mm') = to_char(add_months(current_date, -10), 'yyyy-mm') then 'M10'
                when to_char(min(good_till_days_date::date), 'yyyy-mm') = to_char(add_months(current_date, -11), 'yyyy-mm') then 'M11'
                when to_char(min(good_till_days_date::date), 'yyyy-mm') in (
                    to_char(add_months(current_date, -12), 'yyyy-mm'),
                    to_char(add_months(current_date, -13), 'yyyy-mm'),
                    to_char(add_months(current_date, -14), 'yyyy-mm'),
                    to_char(add_months(current_date, -15), 'yyyy-mm'),
                    to_char(add_months(current_date, -16), 'yyyy-mm'),
                    to_char(add_months(current_date, -17), 'yyyy-mm'),
                    to_char(add_months(current_date, -18), 'yyyy-mm'),
                    to_char(add_months(current_date, -19), 'yyyy-mm'),
                    to_char(add_months(current_date, -20), 'yyyy-mm'),
                    to_char(add_months(current_date, -21), 'yyyy-mm'),
                    to_char(add_months(current_date, -22), 'yyyy-mm'),
                    to_char(add_months(current_date, -23), 'yyyy-mm')
                ) then 'M12-M23'
                else 'M24+'
             end as ftd_bucket
    from eq_summary.order_summary
    where traded_qty > 0
    group by 1
),

traded_today as (
    select distinct client_id::varchar as user_id
    from eq_summary.order_summary
    where traded_qty > 0
    and good_till_days_date::date = current_date::date
    union
    select distinct eq_client_id::varchar
    from eq_mo_oms.eq_orders
    where eq_total_traded_qty > 0 and eq_cf_flag != '-1'
    and eq_msg_code = '2222' and eq_good_till_date::date = current_date::date
    union
    select distinct drv_client_id::varchar
    from eq_mo_oms.drv_orders
    where drv_total_traded_qty > 0 and drv_cf_flag != '-1'
    and drv_msg_code = '2222' and drv_good_till_date::date = current_date::date
    union
    select distinct pm_user_id::varchar
    from mf_transaction.mf_transaction
    where pm_transaction_type = 'PURCHASE'
    and pm_payment_status = 'PAYMENTDONE'
    and transaction_date is not null
    and transaction_date::date = current_date::date
)

-- Total DAU
select 'Total DAU' as bucket, count(distinct user_id) as user_count
from dau

union all

-- DAU who traded today — broken by FTD bucket
select coalesce(f.ftd_bucket, 'M0') as bucket, count(distinct d.user_id) as user_count
from dau d
inner join traded_today t on d.user_id = t.user_id
left join ftd_base f on d.user_id = f.client_id
group by 1

union all

-- DAU who never traded (not in ftd_base at all)
select 'Never Traded' as bucket, count(distinct d.user_id) as user_count
from dau d
left join ftd_base f on d.user_id = f.client_id
where f.client_id is null

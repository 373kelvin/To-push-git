-- Redash query export
-- id: 23071
-- name: user count pre ir , post ir , post_esign_pre_ir
-- created_at: 2026-06-12T23:03:57.532Z
-- updated_at: 2026-06-12T23:10:20.553Z
-- tags: (none)
-- categories: onboarding, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with live_orders as (
    select
        eq_client_id::varchar as user_id,
        eq_order_no::varchar as order_no,
        eq_good_till_date::date as ft_date,
        eq_good_till_date as order_creation_time
    from eq_mo_oms.eq_orders
    where eq_total_traded_qty > 0
      and eq_cf_flag != '-1'
      and eq_msg_code = '2222'

    union all

    select
        drv_client_id::varchar as user_id,
        drv_order_no::varchar as order_no,
        drv_good_till_date::date as ft_date,
        drv_good_till_date as order_creation_time
    from eq_mo_oms.drv_orders
    where drv_total_traded_qty > 0
      and drv_cf_flag != '-1'
      and drv_msg_code = '2222'
),

historical_orders as (
    select
        client_id::varchar as user_id,
        order_no::varchar as order_no,
        good_till_days_date::date as ft_date,
        order_creation_time
    from eq_summary.order_summary
    where traded_qty > 0
    and good_till_days_date::date < current_date
),


all_orders as (
    select * from live_orders
    union all
    select * from historical_orders
),




first_trade as (
    select
        user_id,
        ft_date,
        order_creation_time,
        order_no,
        pre_post
    from (
        select
            user_id,
            ft_date,
            order_creation_time,
            order_no,
            row_number() over (partition by user_id order by ft_date asc, order_creation_time asc) as rn,
            case when b.oms_order_no is not null then 'pre' else 'post' end as pre_post 
        from all_orders a
        left join eq_fo_charter.hold_orders b
        on  a.order_no = b.oms_order_no
        
        
    ) t
    where rn = 1 

),


--NEW--
esign as (
    select
        user_id::varchar as user_id,
        min(created_at) as esign_dt
    from mf_paytmmoney.user_onboarding_journey
    where onboarding_step = 'E_SIGN'
      and sub_product = 'CASH'
      and status = 'VERIFIED'
    group by 1
),

first_fund as (
    select user_id, first_fund_date, first_fund_amt
    from (
        select
            customer_id::varchar as user_id,
            created_at as first_fund_date,
            amount as first_fund_amt,
            row_number() over (partition by customer_id order by created_at asc) as rn
        from eq_fms.fms_txn
        where fms_txn_type = 'C'
          and payment_status = 'S'
    ) t
    where rn = 1
),

ir as (
    select user_id, readiness_date
    from mf_paytmmoney.ir_users
),
--NEW--



base as (
select ft.user_id,ft.ft_date,
channel, pre_post,

--NEW--
case
    when ff.first_fund_amt > 0
     and ff.first_fund_date < ir.readiness_date
     and ff.first_fund_date < ft.order_creation_time
     and ft.ft_date >= es.esign_dt
     and ft.ft_date < ir.readiness_date
    then 1 else 0
end as ft_post_esign_pre_ir
--NEW--


from first_trade ft

left join analytics_team.user_level_channel_new_attribution ch 
on ft.user_id = ch.user_id

--NEW--
left join esign es on ft.user_id = es.user_id
left join first_fund ff on ft.user_id = ff.user_id
left join ir on ft.user_id = ir.user_id
--NEW--

where ft.ft_date >= '2025-10-01'


)





select ft_date,
--channel, ( please check accordingly ) 
count(distinct user_id) as ft_total,
count(distinct case when pre_post = 'pre'  then user_id end)  as ft_pre,
count(distinct case when pre_post = 'post' then user_id end)  as ft_post,

--NEW--
count(distinct case when ft_post_esign_pre_ir = 1 then user_id end) as ft_post_esign_pre_ir
--NEW--


from base
group by 1 
order by 1

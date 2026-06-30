-- Redash query export
-- id: 22741
-- name: LIVE DAU ( Dt.25 may 26 ) Corr (LK Created View)
-- created_at: 2026-05-25T17:16:28.529Z
-- updated_at: 2026-06-01T18:36:00.361Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--Create or replace view live_dau_dtu as 
(with dau as (
    select distinct user_id::varchar as user_id
    from pf_analytics.user_activity_track
    where created_at::date = current_date::date

    union

    select distinct eq_client_id::varchar
    from eq_mo_oms.eq_orders
    where eq_total_traded_qty > 0
      and eq_cf_flag != '-1'
      and eq_msg_code = '2222'
      and eq_good_till_date::date = current_date::date

    union

    select distinct drv_client_id::varchar
    from eq_mo_oms.drv_orders
    where drv_total_traded_qty > 0
      and drv_cf_flag != '-1'
      and drv_msg_code = '2222'
      and drv_good_till_date::date = current_date::date

    -- union

    -- select distinct pm_user_id::varchar
    -- from mf_transaction.mf_transaction
    -- where pm_transaction_type = 'PURCHASE'
    --   and pm_payment_status = 'PAYMENTDONE'
    --   and transaction_date is not null
    --   and transaction_date::date = current_date::date
),

signup as (
    select user_id::varchar as user_id,
           min(created_at) as signup_date
    from mf_paytmmoney.user_profiles
    group by 1
),

first_trade as (
    select cast(client_id as varchar) as user_id,
           min(good_till_days_date::date)                                                    as first_trade_date,
           max(good_till_days_date::date)                                                    as last_trade_date,
           min(case when segment='E' then good_till_days_date::date end)                     as eq_first_trade_date,
           max(case when segment='E' then good_till_days_date::date end)                     as eq_last_trade_date,
           min(case when segment='D' then good_till_days_date::date end)                     as fo_first_trade_date,
           max(case when segment='D' then good_till_days_date::date end)                     as fo_last_trade_date,
           min(case when segment='E' and product='F' then good_till_days_date::date end)     as mtf_first_trade_date,
           max(case when segment='E' and product='F' then good_till_days_date::date end)     as mtf_last_trade_date
    from   eq_summary.order_summary
    where  traded_qty > 0
    group by 1

    union all

    select eq_client_id::varchar                                               as user_id,
           eq_good_till_date::date                                             as first_trade_date,
           eq_good_till_date::date                                             as last_trade_date,
           eq_good_till_date::date                                             as eq_first_trade_date,
           eq_good_till_date::date                                             as eq_last_trade_date,
           null                                                                as fo_first_trade_date,
           null                                                                as fo_last_trade_date,
           case when eq_product_id ='F' then eq_good_till_date::date end          as mtf_first_trade_date,
           case when eq_product_id ='F' then eq_good_till_date::date end          as mtf_last_trade_date
    from   eq_mo_oms.eq_orders
    where  eq_total_traded_qty > 0
      and  eq_cf_flag != '-1'
      and  eq_msg_code = '2222'
      and  eq_good_till_date::date = current_date::date

    union all

    select drv_client_id::varchar                                              as user_id,
           drv_good_till_date::date                                            as first_trade_date,
           drv_good_till_date::date                                            as last_trade_date,
           null                                                                as eq_first_trade_date,
           null                                                                as eq_last_trade_date,
           drv_good_till_date::date                                            as fo_first_trade_date,
           drv_good_till_date::date                                            as fo_last_trade_date,
           null                                                                as mtf_first_trade_date,
           null                                                                as mtf_last_trade_date
    from   eq_mo_oms.drv_orders
    where  drv_total_traded_qty > 0
      and  drv_cf_flag != '-1'
      and  drv_msg_code = '2222'
      and  drv_good_till_date::date = current_date::date
),

first_trade_agg as (
    select user_id,
           min(first_trade_date)        as first_trade_date,
           max(last_trade_date)         as last_trade_date,
           min(eq_first_trade_date)     as eq_first_trade_date,
           max(eq_last_trade_date)      as eq_last_trade_date,
           min(fo_first_trade_date)     as fo_first_trade_date,
           max(fo_last_trade_date)      as fo_last_trade_date,
           min(mtf_first_trade_date)    as mtf_first_trade_date,
           max(mtf_last_trade_date)     as mtf_last_trade_date
    from   first_trade
    group by 1
),



first_mf_cte as (
    select cast(pm_user_id as varchar) as user_id,
           min(transaction_date::date)                                                              as first_mf_transacted,
           min(case when pm_investment_type = 'SIP'     then transaction_date::date end)            as first_sip_date,
           min(case when pm_investment_type = 'LUMPSUM' then transaction_date::date end)            as first_lumpsum_date
    from   mf_transaction.mf_transaction
    where  pm_transaction_type = 'PURCHASE'
      and  pm_payment_status   = 'PAYMENTDONE'
      and  transaction_date is not null
    group by 1
),





-- user_type from ebu logic on historical order_summary
ebu as (
    select client_id::varchar as user_id,
           case
               when to_char(ftd, 'yyyy-mm') in (
                        to_char(add_months(current_date, -1), 'yyyy-mm'),
                        to_char(add_months(current_date, -2), 'yyyy-mm')
                    )                                                                             then 'm1_m2'
               when to_char(ltd, 'yyyy-mm') =  to_char(add_months(current_date,  -1), 'yyyy-mm') then 'repeat'
               when to_char(ltd, 'yyyy-mm') <= to_char(add_months(current_date,  -2), 'yyyy-mm')
                and to_char(ltd, 'yyyy-mm') >= to_char(add_months(current_date, -12), 'yyyy-mm') then 'Business_react'
               when to_char(ltd, 'yyyy-mm') <  to_char(add_months(current_date, -12), 'yyyy-mm') then 'Dormant'
           end as user_type
    from (
        select client_id::varchar                as client_id,
               min(good_till_days_date::date)    as ftd,
               max(good_till_days_date::date)    as ltd
        from eq_summary.order_summary
        where traded_qty > 0
        group by 1
    )
),


eq_aum as (
    select user_id::varchar       as user_id,
           sum(total_aum)         as eq_aum
    from analytics_team.rms_client_security_limit_2
    group by 1
),


mf_aum as (
    select a.user_id::varchar                         as user_id,
           sum(a.total_allocated_units * b.nav)        as mf_aum
    from (
        select isin, cast(user_id as varchar) as user_id,
               total_allocated_units
        from mf_portfolio.portfolio_schemeview
        where total_allocated_units > 0
    ) a
    left join (
        select isin, nav from mf_portfolio.portfolio_latest_nav_info
    ) b on a.isin = b.isin
    group by 1
),

nps as (
    select cast(user_id as varchar)   as user_id,
           sum(total_current_value)   as nps_aum
    from nps_portfolio.nps_schemeview
    group by 1
),

fms_txn as (
    select cast(user_id as varchar)   as user_id,
           last_funds_added_amt
    from (
        select cast(customer_id as varchar)                                              as user_id,
               amount                                                                    as last_funds_added_amt,
               row_number() over (partition by customer_id order by created_at desc)    as rnk
        from eq_fms.fms_txn
        where fms_txn_type   = 'C'
          and payment_status = 'S'
    )
    where rnk = 1
),


final_view as (
    select
        d.user_id,
        s.signup_date,
        o.pan_verified_date,
        o.all_docs_submitted,
        o.esign_date::date,
        o.funds_add_date::date,
        o.ir_ready::date,
        o.fo_ir_ready::date,

        -- from new first_trade_agg (replaces trade_dates)
      ft_agg.first_trade_date::date,
      ft_agg.last_trade_date::date,
      ft_agg.eq_first_trade_date::date,
      ft_agg.eq_last_trade_date::date,
      ft_agg.fo_first_trade_date::date,
      ft_agg.fo_last_trade_date::date,
      ft_agg.mtf_first_trade_date::date,
      ft_agg.mtf_last_trade_date::date,

        -- from first_mf_cte
        mf_ft.first_mf_transacted::date,

        e.user_type,
        fms.last_funds_added_amt,
        (coalesce(eq.eq_aum, 0) + coalesce(mf.mf_aum, 0) + coalesce(n.nps_aum, 0)) as total_aum

    from dau d
    left join signup s               on d.user_id = s.user_id
    left join analytics_team.user_wise_onboarding o on d.user_id = o.user_id::varchar
    left join first_trade_agg ft_agg on d.user_id = ft_agg.user_id   -- replaces trade_dates
    left join first_mf_cte mf_ft     on d.user_id = mf_ft.user_id
    left join ebu e                  on d.user_id = e.user_id
    left join eq_aum eq              on d.user_id = eq.user_id
    left join mf_aum mf              on d.user_id = mf.user_id
    left join nps n                  on d.user_id = n.user_id
    left join fms_txn fms            on d.user_id = fms.user_id
)

select
    count(distinct user_id) as dau,

    -- Funnel drop-off counts (all-time)
    count(distinct case when signup_date is not null and pan_verified_date is null then user_id end)     as signup_but_not_PAN,
    count(distinct case when pan_verified_date is not null and all_docs_submitted is null then user_id end) as pan_but_not_docs_submitted,
    count(distinct case when all_docs_submitted is not null and esign_date is null then user_id end)     as docs_but_not_esign,
    count(distinct case when esign_date is not null and ir_ready is null then user_id end)               as esign_but_not_ir,
    count(distinct case when ir_ready is not null and first_trade_date is null then user_id end)         as ir_but_not_traded,
    count(distinct case when fo_ir_ready is not null and fo_last_trade_date is null then user_id end)    as fo_ir_but_not_fo_traded,
    count(distinct case when first_trade_date is not null then user_id end)                              as Traded_users,
    count(distinct case when fo_last_trade_date is not null then user_id end)                            as fo_users,

    -- Today's activity counts
    count(distinct case when signup_date is not null        and date(signup_date)    = date(getdate()) then user_id end) as signups,
    count(distinct case when pan_verified_date is not null  and date(pan_verified_date) = date(getdate()) then user_id end) as pan_verified,
    count(distinct case when all_docs_submitted is not null and date(all_docs_submitted) = date(getdate()) then user_id end) as docs_submitted,
    count(distinct case when esign_date is not null         and date(esign_date)      = date(getdate()) then user_id end) as esigns,
    count(distinct case when ir_ready is not null           and date(ir_ready)        = date(getdate()) then user_id end) as ir_ready,
    count(distinct case when fo_ir_ready is not null        and date(fo_ir_ready)     = date(getdate()) then user_id end) as fo_ir_ready,
    count(distinct case when first_trade_date is not null    and date(first_trade_date)     = date(getdate()) then user_id end) as Traded,
    count(distinct case when mtf_first_trade_date is not null and date(mtf_first_trade_date) = date(getdate()) then user_id end) as MTF_Traded,
    count(distinct case when fo_first_trade_date is not null  and date(fo_first_trade_date)  = date(getdate()) then user_id end) as FO_first_Traded,
    max(signup_date) as last_updated_date


from final_view
)

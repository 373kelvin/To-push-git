-- Redash query export
-- id: 21285
-- name: Acc FTD M0 to M6 , react , repeat , dormant
-- created_at: 2026-03-02T17:25:31.987Z
-- updated_at: 2026-03-03T04:33:14.487Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with user_trades as (
    select 
        u.user_id,
        min(u.first_trade_date)::date as first_trade_date,
        max(o.exch_order_time)::date as last_trade_date
    from analytics_team.user_wise_onboarding u
    left join eq_summary.order_summary o
        on u.user_id = o.client_id
       and o.traded_qty > 0
    where u.first_trade_date >= '2024-01-01'
   and user_id = 1000045423
    group by u.user_id
),


month_numbers as (
   select 0 as m union all select 1 union all select 2
    union all select 3 union all select 4 union all select 5
    union all select 6 union all select 7 union all select 8
    union all select 9 union all select 10 union all select 11
    union all select 12 union all select 13 union all select 14
    union all select 15 union all select 16 union all select 17
    union all select 18 union all select 19 union all select 20
    union all select 21 union all select 22 union all select 23
    union all select 24 union all select 25 union all select 26
    union all select 27 union all select 28 union all select 29
    union all select 30 union all select 31 union all select 32
    union all select 33 union all select 34 union all select 35
    union all select 36
),


user_months as (
    select 
        ut.user_id,
        dateadd(month, mn.m, ut.first_trade_date) as trade_month_date,
        case 
            when mn.m <= 6 then 'M' || mn.m
            else 'M6+'
        end as m_label
    from user_trades ut
    cross join month_numbers mn
    where dateadd(month, mn.m, ut.first_trade_date) <= current_date
),


ebu_base as (
    select 
        um.user_id,
        to_char(um.trade_month_date,'YYYY-MM') as months,
        case
            when um.trade_month_date = ut.first_trade_date then 'M0'
            
            -- first 6 months label
            when um.trade_month_date <= add_months(ut.first_trade_date, 6) then um.m_label
            
            -- dormant: last trade beyond previous month and older than 1 year
            when um.trade_month_date <= add_months(ut.first_trade_date, 6) then um.m_label
            when ut.last_trade_date is null 
            or ut.last_trade_date < add_months(um.trade_month_date,-12) then 'dormant'
            
            -- repeat: last trade in previous month, not first trade in last 3 months
            when ut.last_trade_date >= add_months(um.trade_month_date,-1)
         and ut.first_trade_date < add_months(um.trade_month_date,-3) then 'repeat'
            
            -- react: last trade beyond previous month but within 1 year
            when ut.last_trade_date < add_months(um.trade_month_date,-1) then 'react'
            else 'repeat'
            
            
         
        end as ebu_base_type
    from user_months um
    join user_trades ut 
        on um.user_id = ut.user_id
)


select 
    user_id,
    months,
    ebu_base_type
from ebu_base
order by user_id, months;

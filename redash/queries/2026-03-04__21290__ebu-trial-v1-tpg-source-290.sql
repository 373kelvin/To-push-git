-- Redash query export
-- id: 21290
-- name: ebu trial v1 tpg  source 290
-- created_at: 2026-03-03T05:56:43.032Z
-- updated_at: 2026-03-04T10:13:20.273Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with user_trades as (
    select 
        a.user_id,
        min(a.first_trade_date)::date as first_trade_date,
        max(b.exch_order_time)::date as last_trade_date
    from analytics_team.user_wise_onboarding a
    left join eq_summary.order_summary b
        on a.user_id = b.client_id
       and b.traded_qty > 0
    where a.first_trade_date >= '2023-01-01'
   -- and user_id = 1000045423
    -- and user_id = 1000017309
     and user_id= 1000042515
    group by a.user_id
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
        a.user_id,
        dateadd(month, b.m, a.first_trade_date) as trade_month_date,
        case 
            when b.m <= 6 then 'M' || b.m
            else 'M6+'
        end as m_label
    from user_trades a
    cross join month_numbers b
    where dateadd(month, b.m, a.first_trade_date) <= current_date
),

ebu_base as (
    select 
        a.user_id,
        to_char(a.trade_month_date,'YYYY-MM') as months,
        case
            when a.trade_month_date = b.first_trade_date then 'M0'
            
            when a.trade_month_date <= dateadd(month, 6, b.first_trade_date) then a.m_label
            
            when b.last_trade_date < add_months(a.trade_month_date, -13)
                 or b.last_trade_date is null
                
                 then 'dormant'
                 
                 
            when b.last_trade_date < add_months(a.trade_month_date, -1) 
            or b.last_trade_date is null then 'react'
            
        
            when b.last_trade_date >= add_months(a.trade_month_date, -1)
                 and b.last_trade_date <= a.trade_month_date
                 and b.first_trade_date < add_months(a.trade_month_date, -3) 
                 then 'repeat'
            else 'react'
            
        end as ebu_base_type
    from user_months a
    join user_trades b 
        on a.user_id = b.user_id
)

select 
    user_id,
    months,
    ebu_base_type
from ebu_base
order by user_id, months;

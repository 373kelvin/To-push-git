-- Redash query export
-- id: 22426
-- name: DTU, DAU, MTU, MAU - Activation month split - PREV 2 month
-- created_at: 2026-05-13T05:13:00.180Z
-- updated_at: 2026-05-15T11:02:40.049Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with ftd_base as (
select   user_id as client_id
       , min(order_date::date) as ftd
       , to_char(ftd, 'yyyy-mm') as ftd_mnth
       , case when ftd_mnth = to_char(add_months(current_date ,   0),'yyyy-mm') then '              M0'
              when ftd_mnth = to_char(add_months(current_date ,  -1),'yyyy-mm') then '             M1'
              when ftd_mnth = to_char(add_months(current_date ,  -2),'yyyy-mm') then '            M2'
              when ftd_mnth = to_char(add_months(current_date ,  -3),'yyyy-mm') then '           M3'
              when ftd_mnth = to_char(add_months(current_date ,  -4),'yyyy-mm') then '          M4'
              when ftd_mnth = to_char(add_months(current_date ,  -5),'yyyy-mm') then '         M5'
              when ftd_mnth = to_char(add_months(current_date ,  -6),'yyyy-mm') then '        M6'
              when ftd_mnth = to_char(add_months(current_date ,  -7),'yyyy-mm') then '       M7'
              when ftd_mnth = to_char(add_months(current_date ,  -8),'yyyy-mm') then '      M8'
              when ftd_mnth = to_char(add_months(current_date ,  -9),'yyyy-mm') then '     M9'
              when ftd_mnth = to_char(add_months(current_date , -10),'yyyy-mm') then '    M10'
              when ftd_mnth = to_char(add_months(current_date , -11),'yyyy-mm') then '   M11'
              when ftd_mnth = to_char(add_months(current_date , -12),'yyyy-mm') then '  M12'
              when ftd_mnth = to_char(add_months(current_date , -13),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -14),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -15),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -16),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -17),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -18),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -19),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -20),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -21),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -22),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -23),'yyyy-mm')
                or ftd_mnth = to_char(add_months(current_date , -24),'yyyy-mm') then ' M13-M24'
              else 'M24+'
              end as ftd_m_mnth
from     analytics_team.user_wise_orders_daily
where    total_orders > 0
group by 1
),

dtu_base as (
select  a.*, b.ftd_m_mnth
from    ( select   user_id
                 , order_date::date as trade_dt
                 , to_char(order_date::date, 'yyyy-mm') as trade_mnth
                 , dense_rank() over (partition by trade_mnth order by trade_dt) as trading_day
          from     analytics_team.user_wise_orders_daily
          where    total_orders > 0
          --changes
          and      order_date::date >= to_char(add_months(current_date, -2),'yyyy-mm-01')
          and      order_date::date <  to_char(current_date::date, 'yyyy-mm-01')
          group by 1, 2   ) as a
                            left join
          ftd_base          as b
                            on a.user_id = b.client_id
),

mtu_base as (
select  b.ftd_m_mnth, a.trade_dt, a.trading_day, count(distinct b.user_id) as mtu
from    (select distinct trade_dt, trading_day 
         from   dtu_base                        ) as a
                                                  left join
         dtu_base                                 as b
                                                  on b.trade_dt <= a.trade_dt
group by 1, 2, 3
),

visits_base as (
select  a.*, b.ftd_m_mnth
from    ( select   user_id
                 , created_at::date as visit_dt
                 , to_char(created_at::date, 'yyyy-mm') as visit_mnth
                 , dense_rank() over (partition by visit_mnth order by visit_dt) as trading_day
          from     pf_analytics.user_activity_track
          
          -- changes
          where    created_at::date >= to_char(add_months(current_date, -2),'yyyy-mm-01')
          and      created_at::date <  to_char(current_date::date, 'yyyy-mm-01')
          and      created_at::date in (select trade_dt from dtu_base)
          group by 1, 2   ) as a
                            left join
          ftd_base          as b
                            on a.user_id = b.client_id
),

mau_base as (
select  b.ftd_m_mnth, a.trade_dt, a.trading_day, count(distinct b.user_id) as mau
from    (select distinct trade_dt, trading_day 
         from   dtu_base                        ) as a
                                                  left join
         visits_base                              as b
                                                  on b.visit_dt <= a.trade_dt
group by 1, 2, 3
)

select   a.ftd_m_mnth, b.trading_day, ftd_base, dau, dtu, mtu, mau
from   ( select   ftd_m_mnth, count(client_id) as ftd_base
         from     ftd_base
         group by 1                                              ) as  a
                                                                   left join
       ( select   ftd_m_mnth, trading_day, count(user_id) as dtu
         from     dtu_base
         group by 1, 2                                           ) as  b
                                                                   on  a.ftd_m_mnth  = b.ftd_m_mnth
                                                                   left join
       ( select   ftd_m_mnth, trading_day, count(user_id) as dau
         from     visits_base
         group by 1, 2                                           ) as  c
                                                                   on  a.ftd_m_mnth  = c.ftd_m_mnth
                                                                   and b.trading_day = c.trading_day
                                                                   left join
        mtu_base                                                   as  d
                                                                   on  a.ftd_m_mnth  = d.ftd_m_mnth
                                                                   and b.trading_day = d.trading_day
                                                                   left join
        mau_base                                                   as  e
                                                                   on  a.ftd_m_mnth  = e.ftd_m_mnth
                                                                   and b.trading_day = e.trading_day
where    b.trading_day is not null
order by 1, 2

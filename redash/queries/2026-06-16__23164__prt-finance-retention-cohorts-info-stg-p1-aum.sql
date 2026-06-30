-- Redash query export
-- id: 23164
-- name: PRT. finance_retention_cohorts_info_stg_p1 AUM
-- created_at: 2026-06-16T17:55:12.400Z
-- updated_at: 2026-06-16T17:55:26.980Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--create materialized view analytics_team.finance_retention_cohorts_info_stg_p1 as


with aum_last_day as (
    select
        user_id,
        date_trunc('month', updated_at::date)::date as aum_month,
        max(updated_at::date) as last_date_in_month
    from analytics_team.rms_client_security_limit_history
    group by 1, 2
),

aum_monthly as (
    select
        h.user_id,
        to_char(l.aum_month, 'yyyy-mm') as aum_mnth,
        h.total_aum
    from aum_last_day l
    join analytics_team.rms_client_security_limit_history h
      on h.user_id = l.user_id
     and h.updated_at::date = l.last_date_in_month
)
select     'Overall' as eq_fo_flag
         , isnull(f.channel, 'Organic') as channel
         , isnull(f.sub_channel, 'NA') as sub_channel
         , a.trade_mnth
         , b.ftd_mnth
         , count(distinct a.client_id) as users
         , sum(orders) as orders
         , sum(total_brokerage) as brokerage
         , max(g.total_aum) as aum

from     ( select   client_id
                  , to_char(good_till_date::date, 'yyyy-mm') as trade_mnth
                  , count(distinct exch_order_no) as orders
           from     eq_summary.trade_summary
           group by 1, 2                                                    ) as  a
                                                                              left join
         ( select distinct user_id, case when channel in ('Paytm', 'P4B', 'Social') then 'Paytm' else channel end as channel,
           sub_channel
           from   analytics_team.user_level_channel_new_attribution         ) as  f
                                                                              on  a.client_id = f.user_id
                                                                              left join
         ( select   cast(user_id as varchar) as client_id
                  , min(date(order_date)   ) as ftd
                  , to_char(ftd, 'yyyy-mm' ) as ftd_mnth
           from     analytics_team.user_wise_orders_daily
           where    total_orders > 0
           group by 1                                                       ) as  b
                                                                              on  a.client_id = b.client_id
                                                                              left join
         ( select   cast(user_id as varchar) as user_id
                  , to_char(date(order_date), 'yyyy-mm') as month
                  , sum(brokerage) as total_brokerage
           from     analytics_team.user_wise_brokerage_daily
           group by 1, 2                                                    ) as  c
                                                                              on  a.client_id  = c.user_id
                                                                              and a.trade_mnth = c.month
left join
aum_monthly as g
on  a.client_id::varchar = g.user_id::varchar
and a.trade_mnth = g.aum_mnth

group by   1, 2, 3, 4, 5

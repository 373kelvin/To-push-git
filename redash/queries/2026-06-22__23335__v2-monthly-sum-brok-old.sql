-- Redash query export
-- id: 23335
-- name: v2 monthly sum brok old
-- created_at: 2026-06-22T23:27:10.444Z
-- updated_at: 2026-06-22T23:27:38.971Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select
    date_trunc('month', order_date)::date as order_month,
    sum(total_brokerage) as total_brokerage,
    sum(fno_brokerage) as fno_brokerage,
    sum(eq_brokerage) as eq_brokerage,
    sum(mtf_brokerage) as mtf_brokerage,
    sum(coalesce(mtf_interest, 0)) as mtf_interest,
    sum(etf_brokerage) as etf_brokerage,
    sum(int_brokerage) as int_brokerage,
    sum(t5_brokerage) as t5_brokerage
from analytics_team.user_wise_brokerage_daily_v2
group by 1
order by 1 desc;

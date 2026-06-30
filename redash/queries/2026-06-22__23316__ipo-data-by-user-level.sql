-- Redash query export
-- id: 23316
-- name: IPO Data by User level
-- created_at: 2026-06-22T05:25:51.020Z
-- updated_at: 2026-06-22T05:25:51.020Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select customer_id, 
min(order_date) as first_trade_date,
max(order_date) as last_trade_date,
application_status, platform, platform_source, max_Amount,exchange_status, application_id, Symbol 
from ipo_data.ipo_application a
left join analytics_team.user_wise_orders_daily_v2 b 
on b.user_id = a.customer_id

where symbol ='BHARATCOAL'
group by 1 ,application_status, platform, platform_source, max_Amount,exchange_status, application_id, Symbol

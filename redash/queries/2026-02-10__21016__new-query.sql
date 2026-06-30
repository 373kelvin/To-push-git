-- Redash query export
-- id: 21016
-- name: New Query
-- created_at: 2026-02-10T09:05:39.114Z
-- updated_at: 2026-02-10T09:05:39.114Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- date symbol , buy , trade qty , turover  and sell trade qty , turnover 

select good_till_days_date::date as trade_date , symbol ,
isNull(sum (case when txn_type = 'B' then traded_qty end ),0) as Buy_qty,
isNull(sum (case when txn_type = 'S' then traded_qty end ),0) as Sell_qty,
isNull(sum (case when txn_type = 'B' then avg_traded_price * traded_qty end ),0) as Buy_turnover,
isNull(sum (case when txn_type = 'S' then avg_traded_price * traded_qty end ),0) as Sell_turnover

from eq_summary.order_summary
where client_id = 90165
group by trade_date , symbol

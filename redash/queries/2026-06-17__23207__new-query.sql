-- Redash query export
-- id: 23207
-- name: New Query
-- created_at: 2026-06-17T17:06:27.958Z
-- updated_at: 2026-06-17T17:06:42.049Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
with trades as (
    select
        client_id,
        exch_order_time,
        exch_order_time::date as trade_date,
        txn_type,
        traded_qty,
        avg_traded_price,
        traded_qty * avg_traded_price as turnover
    from eq_summary.order_summary
    where status = 'Traded'
      and segment = 'E'
      and traded_qty > 0
      and client_id = '1000091363'
),

first_trade as (
    select
        client_id,
        trade_date,
        txn_type as first_txn_type
    from (
        select
            client_id,
            trade_date,
            txn_type,
            row_number() over (
                partition by client_id, trade_date
                order by exch_order_time
            ) as rn
        from trades
    ) x
    where rn = 1
),

eligible_days as (
    select
        ft.client_id,
        ft.trade_date
    from first_trade ft
    join (
        select
            client_id,
            trade_date
        from trades
        where txn_type = 'B'
        group by 1,2
    ) b
        on ft.client_id = b.client_id
       and ft.trade_date = b.trade_date
    where ft.first_txn_type = 'S'
)

select
    t.client_id,
    t.trade_date,
    sum(case when t.txn_type = 'S' then t.turnover else 0 end) as sell_turnover,
    sum(case when t.txn_type = 'B' then t.turnover else 0 end) as buy_turnover,
    count(case when t.txn_type = 'S' then 1 end) as sell_trades,
    count(case when t.txn_type = 'B' then 1 end) as buy_trades
from trades t
join eligible_days e
    on t.client_id = e.client_id
   and t.trade_date = e.trade_date
group by 1,2
order by trade_date;

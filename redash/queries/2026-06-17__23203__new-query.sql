-- Redash query export
-- id: 23203
-- name: New Query
-- created_at: 2026-06-17T15:15:12.541Z
-- updated_at: 2026-06-17T15:15:12.541Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
with trades as (
    select
        client_id,
        symbol,
        exch_order_time,
        exch_order_time::date as trade_date,
        txn_type,
        product,
        traded_qty,
        avg_traded_price
    from eq_summary.order_summary
    where status = 'Traded'
      and segment = 'E'
      and traded_qty > 0
),
day_ranked as (
    select
        *,
        row_number() over (partition by client_id, trade_date order by exch_order_time) as day_rn
    from trades
),
-- first trade of the day, mtf sell
triggers as (
    select
        client_id,
        trade_date,
        symbol as trigger_symbol,
        product,
        exch_order_time as trigger_time,
        traded_qty,
        avg_traded_price
    from day_ranked
    where day_rn = 1
      and txn_type = 'S'
      and product = 'F'
),
-- buys on a different symbol, same day, after the trigger sell
other_buys as (
    select
        t.client_id,
        t.trade_date,
        t.trigger_symbol,
        b.symbol as bought_symbol,
        b.product as bought_product,
        b.exch_order_time as bought_time,
        b.traded_qty,
        b.avg_traded_price
    from triggers t
    join trades b
        on b.client_id = t.client_id
       and b.trade_date = t.trade_date
       and b.txn_type = 'B'
       and b.symbol <> t.trigger_symbol
       and b.exch_order_time > t.trigger_time
)
select
    client_id,
    trade_date,
    trigger_symbol as symbol,
    product,
    'margin_trigger' as event_tag,
    traded_qty,
    avg_traded_price,
    traded_qty * avg_traded_price as turnover,
    trigger_time as txn_time
from triggers

union all

select
    client_id,
    trade_date,
    bought_symbol as symbol,
    bought_product as product,
    'margin_utilized' as event_tag,
    traded_qty,
    avg_traded_price,
    traded_qty * avg_traded_price as turnover,
    bought_time as txn_time
from other_buys

order by client_id, trade_date, txn_time
limit 1000

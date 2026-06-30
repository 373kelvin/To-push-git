-- Redash query export
-- id: 23204
-- name: New Query
-- created_at: 2026-06-17T15:16:04.558Z
-- updated_at: 2026-06-17T15:16:04.558Z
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

-- all MTF sells act as triggers
triggers as (
    select
        client_id,
        trade_date,
        symbol as trigger_symbol,
        product,
        exch_order_time as trigger_time,
        traded_qty,
        avg_traded_price
    from trades
    where txn_type = 'S'
      and product = 'F'
),

-- map each buy to the nearest previous MTF sell
other_buys as (
    select *
    from (
        select
            t.client_id,
            t.trade_date,
            t.trigger_symbol,
            b.symbol as bought_symbol,
            b.product as bought_product,
            b.exch_order_time as bought_time,
            b.traded_qty,
            b.avg_traded_price,
            row_number() over (
                partition by
                    t.client_id,
                    t.trade_date,
                    b.exch_order_time,
                    b.symbol
                order by t.trigger_time desc
            ) as rn
        from triggers t
        join trades b
            on b.client_id = t.client_id
           and b.trade_date = t.trade_date
           and b.txn_type = 'B'
           and b.symbol <> t.trigger_symbol
           and b.exch_order_time > t.trigger_time
    ) x
    where rn = 1
)

-- final output
select
    client_id,
    trade_date,
    trigger_symbol as symbol,
    'S' as txn_type,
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
    'B' as txn_type,
    bought_product as product,
    'margin_utilized' as event_tag,
    traded_qty,
    avg_traded_price,
    traded_qty * avg_traded_price as turnover,
    bought_time as txn_time
from other_buys

order by client_id, trade_date, txn_time
limit 100;

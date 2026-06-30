-- Redash query export
-- id: 22289
-- name: New Query
-- created_at: 2026-05-07T10:44:40.142Z
-- updated_at: 2026-05-07T10:44:40.142Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
--drop table if exists analytics_team.order_level_silver_v1;

--create table analytics_team.order_level_silver_v1 as
(
with brokerage as (
    select
        b.user_id::varchar                    as client_id,
        a.exchange_order_no                   as exch_order_no,
        a.ucc,
        sum(a.brokerage)                      as brokerage
    from (
        select ucc, exchange_order_no, brokerage
        from dbo.vw_cls_trade_fno
        where brokerage is not null
        union all
        select ucc, exchange_order_no, brokerage
        from dbo.vw_cls_trade
        where brokerage is not null
    ) a
    left join mf_paytmmoney.user_onboarding_details b
        on a.ucc = b.equity_ucc
    group by 1, 2, 3
),

order_base as (
    select
        os.client_id::varchar                    as client_id,
        uod.equity_ucc                           as ucc,
        os.exch_order_no,
        os.order_no,

        -- date
        date(os.good_till_days_date)             as trade_date,

        -- exchange
        os.exchange,

        -- segment
        case
            when os.segment = 'E' then 'Equity'
            when os.segment = 'D' then 'FNO'
            else os.segment
        end                                      as segment,

        -- raw product columns
        os.product,
        os.product_name,

        -- product flag
        case
            when os.segment = 'D'                               then 'FNO'
            when os.product_name = 'MTF'                        then 'MTF'
            when os.exch_instrument_type = 'ETF'                then 'ETF'
            when os.segment = 'E' and os.product in ('I','B','V') then 'INT'
            when os.product = 'T'                               then 'T5'
            when os.product_name != 'MTF' and os.segment = 'E' then 'Delivery'
            else 'OTHER'
        end                                      as product_flag,

        -- sub product
        case
            when os.segment = 'D' and os.opt_type in ('CE','PE') then 'OPTIONS'
            when os.segment = 'D'                                then 'FUTURES'
            when os.product_name = 'MTF'                         then 'MTF'
            when os.exch_instrument_type = 'ETF'                 then 'ETF'
            when os.segment = 'E' and os.product in ('I','B','V') then 'INT'
            when os.product = 'T'                                then 'T5'
            when os.product_name != 'MTF' and os.segment = 'E'  then 'Delivery'
            else 'OTHER'
        end                                      as sub_product,

        -- trade details
        os.txn_type,
        os.traded_qty,
        os.avg_traded_price,
        os.traded_qty * os.avg_traded_price      as turnover,

        -- instrument details
        os.symbol,
        os.custom_symbol,
        os.isin,
       -- os.expiry_date,
       -- os.strike_price,
       -- os.opt_type,

        -- platform
        os.platform_name,
        os.channel,
        case
            when lower(os.platform_name) like '%sip%' then 1
            else 0
        end                                      as is_sip

    from eq_summary.order_summary os
    left join mf_paytmmoney.user_onboarding_details uod
        on os.client_id::varchar = uod.user_id::varchar
    where os.traded_qty > 0
)

select
    ob.client_id,
    ob.ucc,
    ob.exch_order_no,
    ob.order_no,
    ob.trade_date,
    ob.exchange,
    ob.segment,
    ob.product,
    ob.product_name,
    ob.product_flag,
    ob.sub_product,
    ob.txn_type,
    ob.traded_qty,
    ob.avg_traded_price,
    ob.turnover,
    ob.symbol,
    ob.custom_symbol,
    ob.isin,
    ob.expiry_date,
    ob.strike_price,
    ob.opt_type,
    ob.platform_name,
    ob.channel,
    ob.is_sip,
    br.brokerage
from order_base ob
left join brokerage br
    on ob.client_id = br.client_id
    and ob.exch_order_no = br.exch_order_no
    limit 10
);

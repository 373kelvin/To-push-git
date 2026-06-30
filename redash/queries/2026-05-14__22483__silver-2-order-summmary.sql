-- Redash query export
-- id: 22483
-- name: Silver 2  order_summmary
-- created_at: 2026-05-14T20:02:48.468Z
-- updated_at: 2026-05-14T20:04:54.515Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--create table analytics_team. silver_order_summary as 

WITH brokerage AS (

    SELECT
        b.user_id::varchar                  AS client_id,
        a.exchange_order_no                AS exch_order_no,
        a.ucc,
        SUM(a.brokerage)                   AS brokerage
    FROM (

        SELECT
            ucc,
            exchange_order_no,
            brokerage,
            'FNO' AS source_segment
        FROM dbo.vw_cls_trade_fno
        WHERE brokerage IS NOT NULL
          AND trade_time::date BETWEEN '2026-02-01' AND '2026-02-28'

        UNION ALL

        SELECT
            ucc,
            exchange_order_no,
            brokerage,
            'EQ' AS source_segment
        FROM dbo.vw_cls_trade
        WHERE brokerage IS NOT NULL
          AND trade_time::date BETWEEN '2026-02-01' AND '2026-02-28'

    ) a

    LEFT JOIN mf_paytmmoney.user_onboarding_details b
        ON a.ucc = b.equity_ucc

    GROUP BY 1,2,3
),

order_base as  (


    select
        os.client_id::varchar                    as client_id,
        uod.equity_ucc                           as ucc,
        os.exch_order_no,
        os.order_no,
        os.good_till_days_date::date             as trade_date,
        os.exchange,
        case
            when os.segment = 'E' then 'Equity'
            when os.segment = 'D' then 'FNO'
            else os.segment
        end as segment,
        os.product,
        os.product_name,
        
        case
    when os.segment = 'D'                                 then 'FNO'
    when os.product_name = 'MTF'                          then 'MTF'
    when os.segment = 'E' and os.product in ('I','B','V') then 'INT'
    when os.product = 'T'                                 then 'T5'
    when os.product_name != 'MTF' and os.segment = 'E' and os.product not in ('I','B','V','F')  then 'DELIVERY'
    else 'OTHER'
end as product_flag,

case
    when os.instrument = 'OPTIDX'             then 'OPTIDX'
    when os.instrument = 'OPTSTK'             then 'OPTSTK'
    when os.instrument = 'FUTSTK'             then 'FUTSTK'
    when os.instrument = 'FUTIDX'             then 'FUTIDX'
    when os.exch_instrument_type = 'ETF'      then 'ETF'       -- moved here
    when os.segment = 'E'                     then 'DELIVERY'  -- EQ/Equity → Delivery
    else null
end as sub_product,
        os.txn_type,
        os.traded_qty,
        os.avg_traded_price,
        os.traded_qty * os.avg_traded_price      as turnover,
        os.symbol,
        os.custom_symbol,
        os.isin,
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
    and os.good_till_days_date::date between '2026-02-01' and '2026-02-28'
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
    ob.platform_name,
    ob.channel,
    ob.is_sip,
    br.brokerage
from order_base ob
left join brokerage br
    on ob.client_id = br.client_id
    and ob.exch_order_no = br.exch_order_no

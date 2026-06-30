-- Redash query export
-- id: 22253
-- name: New Query
-- created_at: 2026-05-05T11:47:08.482Z
-- updated_at: 2026-05-05T11:47:08.482Z
-- tags: (none)
-- categories: onboarding, mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- parameters: start_date, end_date
WITH base_users AS (
    SELECT
        user_id::varchar AS user_id,
        ir_ready AS ir_date_time
    FROM analytics_team.user_wise_onboarding
    WHERE ir_ready::date BETWEEN '{{start_date}}' AND '{{end_date}}'
),
first_trade AS (
    SELECT
        client_id::varchar AS user_id,
        good_till_days_date AS first_trade_date,
        segment,
        exch_instrument_type,
        product_name,
        symbol,
        traded_qty,
        avg_traded_price,
        ROW_NUMBER() OVER (
            PARTITION BY client_id
            ORDER BY good_till_days_date ASC
        ) AS rn
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
),
first_trade_final AS (
    SELECT
        user_id,
        first_trade_date,
        CASE
            WHEN segment = 'D' THEN 'FNO'
            WHEN exch_instrument_type = 'ETF' THEN 'ETF'
            WHEN product_name = 'MTF' THEN 'MTF'
            WHEN segment = 'E' THEN 'Equity'
            ELSE 'Other'
        END AS first_trade_product,
        symbol AS first_trade_name,
        traded_qty,
        avg_traded_price,
        (traded_qty * avg_traded_price) AS first_trade_product_value
        
    FROM first_trade
    WHERE rn = 1
    --and traded_qty >0 
),
first_fund AS (
    SELECT
        b.user_id::varchar AS user_id,
        a.amount AS first_funds_added_amount,
        a.vdt::date AS first_funds_added_date
    FROM (
        SELECT
            ucc,
            amount,
            vdt,
            ROW_NUMBER() OVER (
                PARTITION BY ucc
                ORDER BY vdt ASC, sno ASC
            ) AS rn
        FROM dbo.ledger_staging_new
        WHERE amount > 0
    ) a
    INNER JOIN mf_paytmmoney.user_onboarding_details b
        ON a.ucc = b.equity_ucc
    WHERE a.rn = 1
      AND b.user_id::varchar IN (SELECT user_id FROM base_users)
)
SELECT
    b.user_id,
    b.ir_date_time,
    f.first_funds_added_date,
    f.first_funds_added_amount,
    t.first_trade_date,
    t.first_trade_product,
    t.first_trade_name,
    t.first_trade_product_value
FROM base_users b
LEFT JOIN first_fund f       ON b.user_id = f.user_id
LEFT JOIN first_trade_final t ON b.user_id = t.user_id;

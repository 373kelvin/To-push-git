-- Redash query export
-- id: 22354
-- name: MOM MTF new , reactivated , stopped users
-- created_at: 2026-05-11T07:17:28.832Z
-- updated_at: 2026-05-11T07:17:28.832Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH mtf_trades_hist AS (

    SELECT
        client_id::varchar AS user_id,
        DATE(good_till_days_date) AS trade_date,
        DATE_TRUNC('month', good_till_days_date)::date AS trade_month,
        SUM(traded_qty * avg_traded_price) AS turnover
    FROM eq_summary.ORDER_SUMMARY
    WHERE product_name = 'MTF'
      AND traded_qty > 0
      AND exch_order_no != 0
    GROUP BY 1,2,3

),

mtf_trades_today AS (

    SELECT
        eq_client_id::varchar AS user_id,
        DATE(eq_good_till_date) AS trade_date,
        DATE_TRUNC('month', eq_good_till_date)::date AS trade_month,
        SUM(eq_total_traded_qty * eq_avg_price) AS turnover
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0
      AND eq_cf_flag != '-1'
      AND eq_msg_code = '2222'
      AND eq_product_id = 'F'
      AND DATE(eq_good_till_date) = CURRENT_DATE
    GROUP BY 1,2,3

),

mtf_trades AS (

    SELECT * FROM mtf_trades_hist
    UNION ALL
    SELECT * FROM mtf_trades_today

),

monthly_first_trade AS (

    SELECT
        user_id,
        trade_month,
        MIN(trade_date) AS first_trade_in_month
    FROM mtf_trades
    GROUP BY 1,2

),

user_months AS (

    SELECT DISTINCT
        user_id,
        trade_month
    FROM mtf_trades

),

base AS (

    SELECT
        t.user_id,
        t.trade_date,
        t.trade_month,
        t.turnover,
        m.first_trade_in_month,

        MIN(t.trade_date) OVER (
            PARTITION BY t.user_id
        ) AS first_ever_trade_date

    FROM mtf_trades t
    INNER JOIN monthly_first_trade m
        ON t.user_id = m.user_id
       AND t.trade_month = m.trade_month

),

last_month_flag AS (

    SELECT
        curr.user_id,
        curr.trade_month,
        1 AS traded_last_month
    FROM user_months curr
    INNER JOIN user_months prev
        ON curr.user_id = prev.user_id
       AND prev.trade_month = DATEADD(month, -1, curr.trade_month)

),

historical_flag AS (

    SELECT DISTINCT
        curr.user_id,
        curr.trade_month,
        1 AS traded_before_last_month
    FROM user_months curr
    INNER JOIN user_months hist
        ON curr.user_id = hist.user_id
       AND hist.trade_month < DATEADD(month, -1, curr.trade_month)

)

SELECT

    b.trade_month AS month,                          -- ✅ changed from trade_date to trade_month

    COUNT(DISTINCT CASE
        WHEN b.first_ever_trade_date = b.first_trade_in_month
        THEN b.user_id
    END) AS new_users,

    SUM(CASE
        WHEN b.first_ever_trade_date = b.first_trade_in_month
        THEN b.turnover
        ELSE 0
    END) AS new_user_turnover,

    COUNT(DISTINCT CASE
        WHEN b.first_trade_in_month = b.first_trade_in_month
         AND lm.traded_last_month = 1
        THEN b.user_id
    END) AS reactivated_users,

    SUM(CASE
        WHEN b.first_trade_in_month = b.first_trade_in_month
         AND lm.traded_last_month = 1
        THEN b.turnover
        ELSE 0
    END) AS reactivated_turnover,

    COUNT(DISTINCT CASE
        WHEN b.first_trade_in_month = b.first_trade_in_month
         AND lm.traded_last_month IS NULL
         AND hf.traded_before_last_month = 1
        THEN b.user_id
    END) AS stopped_users,

    SUM(CASE
        WHEN b.first_trade_in_month = b.first_trade_in_month
         AND lm.traded_last_month IS NULL
         AND hf.traded_before_last_month = 1
        THEN b.turnover
        ELSE 0
    END) AS stopped_turnover,

    (
        COUNT(DISTINCT CASE
            WHEN b.first_ever_trade_date = b.first_trade_in_month
            THEN b.user_id
        END)
        +
        COUNT(DISTINCT CASE
            WHEN b.first_trade_in_month = b.first_trade_in_month
             AND lm.traded_last_month = 1
            THEN b.user_id
        END)
        +
        COUNT(DISTINCT CASE
            WHEN b.first_trade_in_month = b.first_trade_in_month
             AND lm.traded_last_month IS NULL
             AND hf.traded_before_last_month = 1
            THEN b.user_id
        END)
    ) AS net_addition

FROM base b

LEFT JOIN last_month_flag lm
       ON b.user_id = lm.user_id
      AND b.trade_month = lm.trade_month

LEFT JOIN historical_flag hf
       ON b.user_id = hf.user_id
      AND b.trade_month = hf.trade_month

GROUP BY 1
ORDER BY 1 DESC;

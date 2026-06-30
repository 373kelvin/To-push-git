-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-MTF_LMTD_VS_MTD
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-MTF_LMTD_VS_MTD
-- fetched_at: 2026-06-30 04:42:44
--
TRUNCATE TABLE analytics_team.mtf_lmtd_mtd;

INSERT INTO analytics_team.mtf_lmtd_mtd
(
    month,
    day_no,
    new_users,
    traded_users,
    orders,
    turnover,
    brokerage,
    user_with_position,
    net_funded,
    gross_funded
)

WITH
trading_days AS (
    SELECT
        dt AS sauda_date,
        ROW_NUMBER() OVER (
            PARTITION BY DATE_TRUNC('month', dt)
            ORDER BY dt
        ) AS trading_day_of_month
    FROM (
        SELECT DISTINCT good_till_days_date::date AS dt
        FROM eq_summary.order_summary
        WHERE traded_qty > 0
          AND good_till_days_date >= '2025-11-01'
    ) a
),

trade_brokerage AS (
    SELECT
        t.exchange_order_no,
        DATE(t.trade_time) AS sauda_date,
        SUM(t.brokerage) AS brokerage
    FROM dbo.vw_cls_trade t
    GROUP BY 1,2
),

cte_mtf_trades_raw AS (
    SELECT
        DATE(o.good_till_days_date) AS sauda_date,
        DATE_TRUNC('month', o.good_till_days_date) AS month_start,
        o.client_id::varchar AS user_id,
        o.exch_order_no,
        o.traded_qty * o.traded_price AS turnover,
        COALESCE(tb.brokerage, 0) AS brokerage
    FROM eq_summary.order_summary o
    LEFT JOIN trade_brokerage tb
        ON o.exch_order_no = tb.exchange_order_no
       AND DATE(o.good_till_days_date) = tb.sauda_date
    WHERE o.product_name = 'MTF'
      AND o.traded_qty > 0
      AND o.exch_order_no <> 0
      AND o.good_till_days_date >= '2025-11-01'
),

cte_mtf_traded_daily AS (
    SELECT
        sauda_date,
        COUNT(DISTINCT user_id)       AS mtf_traded_users,
        COUNT(DISTINCT exch_order_no) AS mtf_orders,
        SUM(turnover)                 AS mtf_turnover,
        SUM(brokerage)                AS mtf_brokerage
    FROM cte_mtf_trades_raw
    GROUP BY 1
),

cte_mtf_user_first_trade_month AS (
    SELECT
        DATE_TRUNC('month', good_till_days_date) AS month_start,
        client_id::varchar AS user_id,
        MIN(DATE(good_till_days_date)) AS first_trade_date_in_month
    FROM eq_summary.order_summary
    WHERE product_name = 'MTF'
      AND traded_qty > 0
      AND exch_order_no <> 0
      AND good_till_days_date >= '2025-11-01'
    GROUP BY 1,2
),

cte_first_mtf_trade AS (
    SELECT
        client_id::varchar AS user_id,
        MIN(DATE(good_till_days_date)) AS first_trade_date
    FROM eq_summary.order_summary
    WHERE product_name = 'MTF'
      AND traded_qty > 0
    GROUP BY 1
),

new_users_daily AS (
    SELECT
        first_trade_date AS sauda_date,
        COUNT(DISTINCT user_id) AS new_mtf_users
    FROM cte_first_mtf_trade
    GROUP BY 1
),

net_value_archive AS (
    SELECT
        DATE(npt_archived_date) AS sauda_date,
        nPT_client_id::varchar  AS user_id,
        SUM(nPT_NET_val * -1)   AS total_net_value
    FROM eq_mo_oms.net_position_table_archive
    WHERE nPT_NET_QTY > 0
      AND nPT_Prod_id = 'F'
    GROUP BY 1,2
),

net_value_live AS (
    SELECT
        DATE(CURRENT_DATE) AS sauda_date,
        nPT_client_id::varchar AS user_id,
        SUM(nPT_NET_val * -1) AS total_net_value
    FROM eq_mo_oms.net_position_table
    WHERE nPT_NET_QTY > 0
      AND nPT_Prod_id = 'F'
    GROUP BY 1,2
),

net_value_daily AS (
    SELECT
        sauda_date,
        COUNT(DISTINCT user_id)         AS mtf_positioned_users,
        SUM(total_net_value) / 10000000 AS total_net_value_in_cr
    FROM (
        SELECT * FROM net_value_archive
        UNION ALL
        SELECT * FROM net_value_live
    ) x
    GROUP BY 1
),

cte_funded_amount AS (
    SELECT
        party_code,
        DATE(sauda_date) AS sauda_date,
        mtfledbal,
        ROW_NUMBER() OVER (
            PARTITION BY party_code, DATE(sauda_date)
            ORDER BY sno DESC
        ) AS rnk
    FROM dbo.tbl_mtf_data
),

cte_ucc AS (
    SELECT user_id, equity_ucc
    FROM mf_paytmmoney.user_onboarding_details
),

funded_amount_daily AS (
    SELECT
        fa.sauda_date,
        COUNT(DISTINCT u.user_id)    AS mtf_funded_users,
        SUM(fa.mtfledbal) / 10000000 AS funded_amount_in_cr
    FROM cte_funded_amount fa
    LEFT JOIN cte_ucc u
        ON fa.party_code = u.equity_ucc
    WHERE fa.rnk = 1
    GROUP BY 1
),

base_data AS (
    SELECT
        d.sauda_date,
        DATE_TRUNC('month', d.sauda_date) AS month_start,
        td.trading_day_of_month,

        COALESCE(nu.new_mtf_users, 0) AS new_mtf_users,
        COALESCE(t.mtf_traded_users, 0) AS mtf_traded_users,
        COALESCE(t.mtf_orders, 0) AS mtf_orders,
        COALESCE(t.mtf_turnover, 0) AS mtf_turnover,
        COALESCE(t.mtf_brokerage, 0) AS mtf_brokerage,

        COUNT(DISTINCT m.user_id) AS cumulative_mtf_traded_users,

        SUM(COALESCE(nu.new_mtf_users, 0)) OVER (
            PARTITION BY DATE_TRUNC('month', d.sauda_date)
            ORDER BY d.sauda_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cumulative_new_mtf_users,

        SUM(COALESCE(t.mtf_orders, 0)) OVER (
            PARTITION BY DATE_TRUNC('month', d.sauda_date)
            ORDER BY d.sauda_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cumulative_mtf_orders,

        SUM(COALESCE(t.mtf_turnover, 0)) OVER (
            PARTITION BY DATE_TRUNC('month', d.sauda_date)
            ORDER BY d.sauda_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cumulative_mtf_turnover,

        SUM(COALESCE(t.mtf_brokerage, 0)) OVER (
            PARTITION BY DATE_TRUNC('month', d.sauda_date)
            ORDER BY d.sauda_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cumulative_mtf_brokerage,

        COALESCE(f.mtf_funded_users, 0) AS mtf_funded_users,
        COALESCE(n.mtf_positioned_users, 0) AS mtf_positioned_users,
        COALESCE(f.funded_amount_in_cr, 0) AS funded_amount_in_cr,
        COALESCE(n.total_net_value_in_cr, 0) AS total_net_value_in_cr

    FROM (
        SELECT DISTINCT sauda_date FROM cte_mtf_traded_daily
        UNION
        SELECT DISTINCT sauda_date FROM funded_amount_daily
        UNION
        SELECT DISTINCT sauda_date FROM net_value_daily
    ) d
    LEFT JOIN cte_mtf_traded_daily t ON d.sauda_date = t.sauda_date
    LEFT JOIN cte_mtf_user_first_trade_month m
        ON m.month_start = DATE_TRUNC('month', d.sauda_date)
       AND m.first_trade_date_in_month <= d.sauda_date
    LEFT JOIN funded_amount_daily f ON d.sauda_date = f.sauda_date
    LEFT JOIN net_value_daily n     ON d.sauda_date = n.sauda_date
    LEFT JOIN new_users_daily nu    ON d.sauda_date = nu.sauda_date
    LEFT JOIN trading_days td       ON d.sauda_date = td.sauda_date
    GROUP BY
        d.sauda_date, month_start, td.trading_day_of_month,
        nu.new_mtf_users, t.mtf_traded_users, t.mtf_orders,
        t.mtf_turnover, t.mtf_brokerage,
        f.mtf_funded_users, n.mtf_positioned_users,
        f.funded_amount_in_cr, n.total_net_value_in_cr
),

latest_month_td AS (
    SELECT MAX(trading_day_of_month) AS max_trading_day
    FROM base_data
    WHERE month_start = (SELECT MAX(month_start) FROM base_data)
)

SELECT
    TO_CHAR(month_start, 'Mon-YY') AS month,
    trading_day_of_month           AS day_no,
    cumulative_new_mtf_users       AS new_users,
    cumulative_mtf_traded_users    AS traded_users,
    cumulative_mtf_orders          AS orders,
    cumulative_mtf_turnover        AS turnover,
    cumulative_mtf_brokerage       AS brokerage,
    mtf_funded_users               AS user_with_position,
    ABS(funded_amount_in_cr)       AS net_funded,
    ABS(total_net_value_in_cr)     AS gross_funded
FROM base_data
WHERE trading_day_of_month = (SELECT max_trading_day FROM latest_month_td)
ORDER BY month_start DESC;

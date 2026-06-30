-- Redash query export
-- id: 22828
-- name: MTF DATA DOD
-- created_at: 2026-06-01T05:16:10.489Z
-- updated_at: 2026-06-25T05:57:12.344Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH overall_ir AS (
    SELECT
        user_id,
        MIN(readiness_date)::DATE AS overall_ir_date
    FROM mf_paytmmoney.ir_users
    WHERE financial_product = 'EQUITY'
      AND status = 'ACTIVE'
    GROUP BY user_id
),

mtf_ir AS (
    SELECT
        user_id,
        MIN(readiness_date)::DATE AS mtf_ir_date
    FROM mf_paytmmoney.ir_users
    WHERE financial_product = 'EQUITY'
      AND sub_product = 'MTF'
      AND status = 'ACTIVE'
    GROUP BY user_id
),

mtf_trades AS (
    SELECT
        client_id::VARCHAR AS user_id,
        MIN(good_till_days_date)::DATE AS mtf_first_trade_date
    FROM eq_summary.order_summary
    WHERE status = 'Traded'
      AND traded_qty >= 1
      AND product_name = 'MTF'
    GROUP BY client_id
),

combined AS (
    SELECT
        o.user_id,
        o.overall_ir_date,
        m.mtf_ir_date,
        t.mtf_first_trade_date
    FROM overall_ir o
    LEFT JOIN mtf_ir m
        ON o.user_id = m.user_id
    LEFT JOIN mtf_trades t
        ON o.user_id = t.user_id
),

/* ========================= */
/* REDSHIFT SAFE DAY SPINE   */
/* ========================= */
day_spine AS (
    SELECT
        DATEADD(day, -seq, CURRENT_DATE)::DATE AS dt
    FROM (
        SELECT ROW_NUMBER() OVER () - 1 AS seq
        FROM pg_catalog.pg_class
    ) x
    WHERE seq <= 365
),

final AS (
    SELECT
        ds.dt AS day,

        COUNT(DISTINCT CASE
            WHEN c.overall_ir_date = ds.dt THEN c.user_id
        END) AS overall_ir_users,

        COUNT(DISTINCT CASE
            WHEN c.mtf_ir_date = ds.dt THEN c.user_id
        END) AS mtf_ir_users,

        COUNT(DISTINCT CASE
            WHEN c.mtf_ir_date = ds.dt
             AND c.overall_ir_date = c.mtf_ir_date
            THEN c.user_id
        END) AS mtf_ir_same_day_as_overall_ir,

        COUNT(DISTINCT CASE
            WHEN c.mtf_ir_date = ds.dt
             AND c.overall_ir_date < c.mtf_ir_date
            THEN c.user_id
        END) AS mtf_ir_after_overall_ir,

        COUNT(DISTINCT CASE
            WHEN c.mtf_first_trade_date = ds.dt
            THEN c.user_id
        END) AS total_first_mtf_trades,

        COUNT(DISTINCT CASE
            WHEN c.mtf_first_trade_date = ds.dt
             AND c.mtf_ir_date = c.mtf_first_trade_date
            THEN c.user_id
        END) AS m0_first_mtf_trade,

        COUNT(DISTINCT CASE
            WHEN c.mtf_first_trade_date = ds.dt
             AND c.mtf_ir_date < c.mtf_first_trade_date
            THEN c.user_id
        END) AS m1_plus_first_mtf_trade

    FROM day_spine ds
    LEFT JOIN combined c
        ON 1 = 1
    GROUP BY 1
)

SELECT *
FROM final
ORDER BY day desc limit 1000

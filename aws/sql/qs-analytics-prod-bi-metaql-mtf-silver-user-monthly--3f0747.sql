-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-metaql-mtf_silver_user_monthly
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-metaql-mtf_silver_user_monthly
-- fetched_at: 2026-06-30 04:15:32
--
-- Step 1: retention (rolling 2 quarters = last 6 months)
DELETE FROM analytics_silver.mtf_silver_user_monthly
WHERE
    snapshot_month < DATEADD (
        month,
        -6,
        DATE_TRUNC('quarter', CURRENT_DATE)::DATE
    );

-- Step 2: clear current month for MTD refresh
DELETE FROM analytics_silver.mtf_silver_user_monthly
WHERE
    snapshot_month = DATE_TRUNC(
        'month',
        CURRENT_DATE - INTERVAL '1 DAY'
    )::DATE;

-- Step 3: insert MTD aggregates for current month
INSERT INTO
    analytics_silver.mtf_silver_user_monthly (
        snapshot_month,
        user_id,
        equity_ucc,
        mtf_trades,
        mtf_buy_trades,
        mtf_sell_trades,
        mtf_turnover,
        mtf_buy_turnover,
        mtf_sell_turnover,
        mtf_distinct_symbols,
        mtf_orders_rejected,
        mtf_orders_cancelled,
        mtf_orders_executed,
        mtf_book_size_avg,
        mtf_book_size_eom,
        mtf_brokerage,
        mtf_interest,
        is_funded_eom,
        is_first_mtf_in_period,
        is_first_trade_pre_eq,
        first_trade_month,
        first_mtf_date,
        data_through_date
    )
WITH
    m AS (
        SELECT DATE_TRUNC(
                'month', CURRENT_DATE - INTERVAL '1 DAY'
            )::DATE AS mo, (
                CURRENT_DATE - INTERVAL '1 DAY'
            )::DATE AS thru
    ),
    bridge AS (
        SELECT user_id::varchar AS user_id, equity_ucc
        FROM mf_paytmmoney.user_onboarding_details
    ),
    first_mtf AS (
        SELECT
            client_id::varchar AS user_id,
            MIN(DATE (good_till_days_date)) AS first_mtf_date,
            DATE_TRUNC(
                'month',
                MIN(good_till_days_date)
            )::DATE AS first_trade_month
        FROM eq_summary.order_summary
        WHERE
            product_name = 'MTF'
            AND traded_qty > 0
            AND exch_order_no != 0
        GROUP BY
            1
    ),
    first_eq AS (
        SELECT
            client_id::varchar AS user_id,
            MIN(DATE (good_till_days_date)) AS first_eq_date
        FROM eq_summary.order_summary
        WHERE
            product_name <> 'MTF'
            AND traded_qty > 0
        GROUP BY
            1
    ),
    trade_agg AS (
        SELECT
            client_id::varchar AS user_id,
            COUNT(
                DISTINCT CASE
                    WHEN traded_qty > 0
                    AND exch_order_no != 0 THEN exch_order_no
                END
            ) AS mtf_trades,
            COUNT(
                DISTINCT CASE
                    WHEN traded_qty > 0
                    AND exch_order_no != 0
                    AND txn_type = 'B' THEN exch_order_no
                END
            ) AS mtf_buy_trades,
            COUNT(
                DISTINCT CASE
                    WHEN traded_qty > 0
                    AND exch_order_no != 0
                    AND txn_type = 'S' THEN exch_order_no
                END
            ) AS mtf_sell_trades,
            SUM(
                CASE
                    WHEN traded_qty > 0 THEN traded_qty * avg_traded_price
                END
            ) AS mtf_turnover,
            SUM(
                CASE
                    WHEN traded_qty > 0
                    AND txn_type = 'B' THEN traded_qty * avg_traded_price
                END
            ) AS mtf_buy_turnover,
            SUM(
                CASE
                    WHEN traded_qty > 0
                    AND txn_type = 'S' THEN traded_qty * avg_traded_price
                END
            ) AS mtf_sell_turnover,
            COUNT(DISTINCT custom_symbol) AS mtf_distinct_symbols,
            COUNT(
                DISTINCT CASE
                    WHEN status = 'Rejected'
                    AND exch_order_no != 0 THEN exch_order_no
                END
            ) AS mtf_orders_rejected,
            COUNT(
                DISTINCT CASE
                    WHEN status IN ('Cancelled', 'O-Cancelled')
                    AND exch_order_no != 0 THEN exch_order_no
                END
            ) AS mtf_orders_cancelled,
            COUNT(
                DISTINCT CASE
                    WHEN traded_qty > 0
                    AND exch_order_no != 0 THEN exch_order_no
                END
            ) AS mtf_orders_executed
        FROM eq_summary.order_summary
        WHERE
            product_name = 'MTF'
            AND DATE (good_till_days_date) BETWEEN (
                SELECT mo
                FROM m
            ) AND (
                SELECT thru
                FROM m
            )
        GROUP BY
            1
    ),
    book_avg AS (
        SELECT b.user_id, AVG(t.mtfledbal * -1) AS mtf_book_size_avg
        FROM (
                SELECT
                    party_code, mtfledbal, sauda_date, ROW_NUMBER() OVER (
                        PARTITION BY
                            party_code, DATE (sauda_date)
                        ORDER BY sno DESC
                    ) AS rnk
                FROM dbo.tbl_mtf_data
                WHERE
                    DATE (sauda_date) BETWEEN (
                        SELECT mo
                        FROM m
                    ) AND (
                        SELECT thru
                        FROM m
                    )
            ) t
            LEFT JOIN bridge b ON t.party_code = b.equity_ucc
        WHERE
            t.rnk = 1
            AND b.user_id IS NOT NULL
        GROUP BY
            b.user_id
    ),
    book_eom AS (
        SELECT b.user_id, GREATEST(SUM(t.mtfledbal * -1), 0) AS mtf_book_size_eom
        FROM (
                SELECT party_code, mtfledbal, ROW_NUMBER() OVER (
                        PARTITION BY
                            party_code, DATE (sauda_date)
                        ORDER BY sno DESC
                    ) AS rnk
                FROM dbo.tbl_mtf_data
                WHERE
                    DATE (sauda_date) = (
                        SELECT thru
                        FROM m
                    )
            ) t
            LEFT JOIN bridge b ON t.party_code = b.equity_ucc
        WHERE
            t.rnk = 1
            AND b.user_id IS NOT NULL
        GROUP BY
            b.user_id
        HAVING
            SUM(t.mtfledbal * -1) > 0
    ),
    brokerage AS (
        SELECT
            user_id::varchar AS user_id,
            SUM(mtf_brokerage) AS mtf_brokerage
        FROM analytics_team.user_wise_brokerage_daily_v2
        WHERE
            DATE (order_date) BETWEEN (
                SELECT mo
                FROM m
            ) AND (
                SELECT thru
                FROM m
            )
            AND mtf_brokerage > 0
        GROUP BY
            1
    ),
    interest AS (
        SELECT b.user_id, SUM(a.interest_charges) AS mtf_interest
        FROM dbo.staging_accrual_charges_mtf a
            LEFT JOIN bridge b ON a.ucc = b.equity_ucc
        WHERE
            DATE (a.dpc_date) BETWEEN (
                SELECT mo
                FROM m
            ) AND (
                SELECT thru
                FROM m
            )
            AND a.interest_charges > 0
        GROUP BY
            1
    ),
    all_users AS (
        SELECT user_id
        FROM trade_agg
        UNION
        SELECT user_id
        FROM brokerage
        UNION
        SELECT user_id
        FROM interest
        UNION
        SELECT user_id
        FROM book_avg
        UNION
        SELECT user_id
        FROM book_eom
    )
SELECT (
        SELECT mo
        FROM m
    ) AS snapshot_month,
    u.user_id,
    br.equity_ucc,
    COALESCE(t.mtf_trades, 0),
    COALESCE(t.mtf_buy_trades, 0),
    COALESCE(t.mtf_sell_trades, 0),
    COALESCE(t.mtf_turnover, 0),
    COALESCE(t.mtf_buy_turnover, 0),
    COALESCE(t.mtf_sell_turnover, 0),
    COALESCE(t.mtf_distinct_symbols, 0),
    COALESCE(t.mtf_orders_rejected, 0),
    COALESCE(t.mtf_orders_cancelled, 0),
    COALESCE(t.mtf_orders_executed, 0),
    COALESCE(bm.mtf_book_size_avg, 0),
    COALESCE(be.mtf_book_size_eom, 0),
    COALESCE(k.mtf_brokerage, 0),
    COALESCE(i.mtf_interest, 0),
    CASE
        WHEN COALESCE(be.mtf_book_size_eom, 0) > 0 THEN 1
        ELSE 0
    END,
    CASE
        WHEN fm.first_trade_month = (
            SELECT mo
            FROM m
        ) THEN 1
        ELSE 0
    END,
    CASE
        WHEN fe.first_eq_date IS NOT NULL
        AND fm.first_mtf_date > fe.first_eq_date THEN 1
        ELSE 0
    END,
    fm.first_trade_month,
    fm.first_mtf_date,
    (
        SELECT thru
        FROM m
    ) AS data_through_date
FROM
    all_users u
    LEFT JOIN trade_agg t ON u.user_id = t.user_id
    LEFT JOIN brokerage k ON u.user_id = k.user_id
    LEFT JOIN interest i ON u.user_id = i.user_id
    LEFT JOIN book_avg bm ON u.user_id = bm.user_id
    LEFT JOIN book_eom be ON u.user_id = be.user_id
    LEFT JOIN bridge br ON u.user_id = br.user_id
    LEFT JOIN first_mtf fm ON u.user_id = fm.user_id
    LEFT JOIN first_eq fe ON u.user_id = fe.user_id
WHERE
    u.user_id IS NOT NULL;

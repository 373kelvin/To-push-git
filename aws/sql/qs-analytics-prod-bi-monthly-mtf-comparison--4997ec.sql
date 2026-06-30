-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-monthly_mtf_comparison
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-monthly_mtf_comparison
-- fetched_at: 2026-06-30 04:19:25
--
Drop table analytics_team.mtf_monthly_comparision;
CREATE TABLE analytics_team.mtf_monthly_comparision AS
WITH trade_brokerage AS (
    SELECT
        t.exchange_order_no,
        u.user_id::varchar AS user_id,
        SUM(t.brokerage) AS brokerage
    FROM dbo.vw_cls_trade t
    LEFT JOIN mf_paytmmoney.user_onboarding_details u
        ON t.ucc = u.equity_ucc
    GROUP BY 1,2
),

trading_days AS (
    SELECT
        DATE(good_till_days_date) AS trade_day,
        DATE_TRUNC('month', good_till_days_date) AS trade_month
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
    GROUP BY 1,2
),

last_trading_day AS (
    SELECT
        trade_month,
        MAX(trade_day) AS last_trade_day
    FROM trading_days
    GROUP BY 1
),

ranked_months AS (
    SELECT
        trade_month,
        last_trade_day,
        ROW_NUMBER() OVER (ORDER BY trade_month DESC) AS rn
    FROM last_trading_day
),

latest_fund AS (
    SELECT
        t.party_code,
        u.user_id::varchar AS user_id,
        DATE(t.sauda_date) AS sauda_date,
        ABS(t.mtfledbal) AS fa
    FROM (
        SELECT
            party_code,
            sauda_date,
            mtfledbal,
            sno,
            ROW_NUMBER() OVER (
                PARTITION BY party_code, DATE(sauda_date)
                ORDER BY sno DESC
            ) AS rnk
        FROM dbo.tbl_mtf_data
    ) t
    LEFT JOIN mf_paytmmoney.user_onboarding_details u
        ON t.party_code = u.equity_ucc
    WHERE t.rnk = 1
),

bucketed_snapshot AS (
    SELECT
        rm.trade_month,
        lf.user_id,
        lf.fa,
        CASE
            WHEN lf.fa < 100000 THEN 'a. less than 1L'
            WHEN lf.fa < 2500000 THEN 'b. between 1L-25L'
            WHEN lf.fa < 5000000 THEN 'c. between 25L-50L'
            WHEN lf.fa < 10000000 THEN 'd. between 50L-1Cr'
            ELSE 'e. more than 1Cr'
        END AS mtf
    FROM ranked_months rm
    JOIN latest_fund lf
        ON lf.sauda_date = rm.last_trade_day
    WHERE rm.rn <= 3
),

monthly_user_trades AS (
    SELECT
        DATE_TRUNC('month', os.good_till_days_date) AS trade_month,
        os.client_id::varchar AS user_id,
        COUNT(DISTINCT os.exch_order_no) AS orders,
        SUM(os.traded_qty * os.avg_traded_price) AS turnover,
        SUM(tb.brokerage) AS brokerage
    FROM eq_summary.order_summary os
    LEFT JOIN trade_brokerage tb
        ON os.exch_order_no::varchar = tb.exchange_order_no
       AND os.client_id::varchar = tb.user_id
    WHERE os.product_name = 'MTF'
      AND os.traded_qty > 0
    GROUP BY 1,2
),

bucketed_monthly_trades AS (
    SELECT
        mut.trade_month,
        bs.mtf,
        mut.user_id,
        mut.orders,
        mut.turnover,
        mut.brokerage
    FROM monthly_user_trades mut
    JOIN bucketed_snapshot bs
        ON mut.trade_month = bs.trade_month
       AND mut.user_id = bs.user_id
),

monthly_bucket_agg AS (
    SELECT
        trade_month,
        mtf,
        COUNT(DISTINCT user_id) AS traded_users,
        SUM(orders) AS orders,
        SUM(turnover) / 10000000 AS turnover,
        SUM(brokerage) / 100000 AS brokerage
    FROM bucketed_monthly_trades
    GROUP BY 1,2
),

snapshot_agg AS (
    SELECT
        trade_month,
        mtf,
        SUM(fa) / 10000000 AS book_size,
        COUNT(DISTINCT user_id) AS open_position,
        SUM(fa) / 10000000 AS funded_amount
    FROM bucketed_snapshot
    GROUP BY 1,2
),

main_data AS (
    SELECT
        CASE
            WHEN rm.rn = 1 THEN 'M0'
            WHEN rm.rn = 2 THEN 'M-1'
        END AS month_tag,
        sa.mtf,
        sa.book_size,
        sa.open_position,
        sa.funded_amount,
        COALESCE(mb.traded_users, 0) AS traded_users,
        COALESCE(mb.orders, 0) AS orders,
        COALESCE(mb.turnover, 0) AS turnover,
        COALESCE(mb.brokerage, 0) AS brokerage
    FROM ranked_months rm
    JOIN snapshot_agg sa
        ON rm.trade_month = sa.trade_month
    LEFT JOIN monthly_bucket_agg mb
        ON rm.trade_month = mb.trade_month
       AND sa.mtf = mb.mtf
    WHERE rm.rn <= 2
),

total_data AS (
    SELECT
        month_tag,
        'TOTAL' AS mtf,
        SUM(book_size) AS book_size,
        SUM(open_position) AS open_position,
        SUM(funded_amount) AS funded_amount,
        SUM(traded_users) AS traded_users,
        SUM(orders) AS orders,
        SUM(turnover) AS turnover,
        SUM(brokerage) AS brokerage
    FROM main_data
    GROUP BY 1
)

SELECT *,
    ROUND(
        100.0 * book_size /
        SUM(CASE WHEN mtf != 'TOTAL' THEN book_size END)
        OVER (PARTITION BY month_tag),
        2
    ) AS bsp,
    ROUND(
        100.0 * funded_amount /
        SUM(CASE WHEN mtf != 'TOTAL' THEN funded_amount END)
        OVER (PARTITION BY month_tag),
        2
    ) AS fap
FROM (
    SELECT * FROM main_data
    UNION ALL
    SELECT * FROM total_data
) x
ORDER BY
    CASE month_tag WHEN 'M0' THEN 1 WHEN 'M-1' THEN 2 ELSE 3 END,
    CASE WHEN mtf = 'TOTAL' THEN 99 ELSE 1 END,
    mtf;

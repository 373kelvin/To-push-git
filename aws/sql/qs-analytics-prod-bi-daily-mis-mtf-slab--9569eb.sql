-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-daily_mis_mtf_slab
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-daily_mis_mtf_slab
-- fetched_at: 2026-06-30 05:02:24
--
truncate table analytics_team.prem_temp_test;
 INSERT INTO analytics_team.prem_temp_test (
    day_tag,
    day,
    MTF,
    book_size,
    open_position,
    traded_users,
    brokerage,
    turnover,
    orders,
    funded_amount,
    bsp,
    fap
)   WITH trade_brokerage AS (
        SELECT 
            t.exchange_order_no,
            user_id, 
            ucc,
            SUM(t.brokerage) AS brokerage
        FROM dbo.vw_cls_trade t
        LEFT JOIN mf_paytmmoney.user_onboarding_details u 
            ON t.ucc = u.equity_ucc
        GROUP BY 1, 2, 3
    ),

    top_dates AS (
        SELECT DISTINCT date(good_till_days_date) AS good_till_days_date
        FROM eq_summary.order_summary
        WHERE traded_qty > 0
        ORDER BY good_till_days_date DESC
        LIMIT 5
    ),

    ranked_dates AS (
        SELECT
            good_till_days_date,
            ROW_NUMBER() OVER (ORDER BY good_till_days_date DESC) AS rn
        FROM top_dates
    ),

    fund_amount AS (
        SELECT 
            party_code pc,
            sauda_date sd,
            SUM(ABS(mtfledbal)) AS fa
        FROM (
            SELECT * 
            FROM (
                SELECT 
                    party_code, 
                    DATE(sauda_date) AS sauda_date,
                    mtfledbal,
                    sno,
                    ROW_NUMBER() OVER (
                        PARTITION BY party_code, sauda_date
                        ORDER BY sno DESC
                    ) AS rnk
                FROM dbo.tbl_mtf_data  
            ) a  
            WHERE rnk = 1
        ) a
        GROUP BY 1, 2
    ),

    order_user_base AS (
        SELECT 
            DATE(os.good_till_days_date) AS day,
            os.client_id::VARCHAR AS user_id,
            SUM(tb.brokerage) AS brokerage,
            SUM(os.traded_qty * os.avg_traded_price) AS turnover,
            COUNT(DISTINCT os.exch_order_no) AS orders
        FROM eq_summary.ORDER_SUMMARY os
        LEFT JOIN trade_brokerage tb 
            ON os.exch_order_no::VARCHAR = tb.exchange_order_no::VARCHAR
            AND os.client_id::VARCHAR = tb.user_id
        WHERE 
            os.product_name = 'MTF'
            AND os.traded_qty > 0 
            AND os.exch_order_no != 0
        GROUP BY 1, 2
    ),

    data AS (
        SELECT 
            COALESCE(a.day, DATE(b.sauda_date)) AS day,
            COALESCE(b.bucket, 'z. unknown') AS bucket,
            SUM(b.mtfledbal) AS funded_amt,
            COUNT(DISTINCT b.user_id) AS base,
            COUNT(DISTINCT a.user_id) AS ordering_users,
            SUM(a.brokerage) AS brokerage,
            SUM(a.turnover) AS turnover,
            SUM(a.orders) AS orders,
            SUM(fa) AS fa
        FROM order_user_base a
        FULL JOIN (
            SELECT * FROM (
                SELECT *,
                    ROW_NUMBER() OVER (
                        PARTITION BY party_code, CAST(sauda_date AS DATE)
                        ORDER BY party_code
                    ) AS rnk,
                    CASE 
                        WHEN ABS(fa) < 100000.00 THEN 'a. less than 1L'
                        WHEN ABS(fa) >= 100000.00 AND ABS(fa) < 2500000.00 THEN 'b. between 1L-25L'
                        WHEN ABS(fa) >= 2500000.00 AND ABS(fa) < 5000000.00 THEN 'c. between 25L-50L'
                        WHEN ABS(fa) >= 5000000.00 AND ABS(fa) < 10000000.00 THEN 'd. between 50L-1Cr'
                        WHEN ABS(fa) >= 10000000.00 THEN 'e. more than 1Cr'
                    END AS bucket
                FROM (
                    SELECT 
                        equity_ucc AS party_code,
                        NPT_client_id::VARCHAR AS user_id,
                        SUM(ABS(NPT_NET_val)) AS mtfledbal,
                        DATE(npt_archived_date) AS sauda_date
                    FROM eq_mo_oms.net_position_table_archive sub
                    LEFT JOIN mf_paytmmoney.user_onboarding_details u 
                        ON sub.NPT_client_id = u.user_id
                    WHERE 
                        NPT_NET_QTY > 0
                        AND NPT_Prod_id = 'F'
                    GROUP BY 1, 2, 4

                    UNION ALL 

                    SELECT 
                        equity_ucc AS party_code,
                        NPT_client_id::VARCHAR AS user_id,
                        SUM(ABS(NPT_NET_val)) AS mtfledbal,
                        DATE(current_date) AS sauda_date
                    FROM eq_mo_oms.net_position_table sub
                    LEFT JOIN mf_paytmmoney.user_onboarding_details u 
                        ON sub.NPT_client_id = u.user_id
                    WHERE 
                        NPT_NET_QTY > 0
                        AND NPT_Prod_id = 'F'
                    GROUP BY 1, 2, 4
                ) mtf_daily_funded_amount3  
                LEFT JOIN fund_amount b 
                    ON mtf_daily_funded_amount3.party_code = b.pc 
                    AND mtf_daily_funded_amount3.sauda_date = b.sd
            ) 
            WHERE rnk = 1
        ) b 
            ON DATE(a.day) = DATE(b.sauda_date) 
            AND a.user_id = b.user_id
        GROUP BY COALESCE(a.day, DATE(b.sauda_date)), COALESCE(b.bucket, 'z. unknown')
    ),

    main_data AS (
        SELECT 
            CASE 
                WHEN DATE(day) = good_till_days_date AND rn = 1 THEN 'T-1'
                WHEN DATE(day) = good_till_days_date AND rn = 2 THEN 'T-2'
                ELSE NULL
            END AS day_tag,
            day,
            CASE 
                WHEN bucket IN ('a. less than 1L', 'z. unknown') THEN 'a. less than 1L'
                ELSE bucket 
            END AS MTF,
            COALESCE(SUM(funded_amt), 0)/10000000 AS book_size,
            COALESCE(SUM(base), 0) AS open_position,
            COALESCE(SUM(ordering_users), 0) AS traded_users,
            COALESCE(SUM(brokerage), 0)/100000 AS brokerage,
            COALESCE(SUM(turnover), 0)/10000000 AS turnover,
            COALESCE(SUM(orders), 0) AS orders,
            COALESCE(SUM(fa), 0)/10000000 AS funded_amount
        FROM data a
        LEFT JOIN ranked_dates b 
            ON a.day = b.good_till_days_date
        WHERE 
            brokerage IS NOT NULL 
            AND rn IN (1, 2)
        GROUP BY 
            day,
            day_tag,
            CASE 
                WHEN bucket IN ('a. less than 1L', 'z. unknown') THEN 'a. less than 1L'
                ELSE bucket 
            END
    ),

total_data AS (
        SELECT 
            day_tag,
            day,
            'TOTAL' AS MTF,
            SUM(book_size) AS book_size,
            SUM(open_position) AS open_position,
            SUM(traded_users) AS traded_users,
            SUM(brokerage) AS brokerage,
            SUM(turnover) AS turnover,
            SUM(orders) AS orders,
            SUM(funded_amount) AS funded_amount
        FROM main_data
        GROUP BY day_tag, day
    ),

combined as (SELECT * FROM main_data
    UNION ALL
    SELECT * FROM total_data
)
SELECT 
    day_tag,
    day,
    MTF,
    book_size,
    open_position,
    traded_users,
    brokerage,
    turnover,
    orders,
    funded_amount,
    ROUND(
    100.0 * book_size / SUM(CASE WHEN MTF != 'TOTAL' THEN book_size END) 
        OVER (PARTITION BY day_tag), 
    2
) AS bsp,
ROUND(
    100.0 * funded_amount / SUM(CASE WHEN MTF != 'TOTAL' THEN funded_amount END) 
        OVER (PARTITION BY day_tag), 
    2
) AS fap
FROM combined
ORDER BY 
    day DESC,
    CASE WHEN MTF = 'TOTAL' THEN 99 ELSE 1 END,
    MTF;

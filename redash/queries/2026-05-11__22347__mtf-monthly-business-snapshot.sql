-- Redash query export
-- id: 22347
-- name: MTF Monthly Business Snapshot
-- created_at: 2026-05-10T21:22:22.720Z
-- updated_at: 2026-05-11T05:35:34.027Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH base AS (
    SELECT a.*,fa,orders,turnover,
           to_char(mtf_ir_ready,'yyyy-mm') AS ir_months,
           to_char(mtf_first_trade_date,'yyyy-mm') AS ftd_months,
           booksize
    FROM 
    (SELECT user_id, ucc, date(order_date) AS order_day,  -- renamed: date → order_day
            sum(mtf_interest) AS mtf_interest, 
            sum(mtf_brokerage) AS mtf_brokerage
     FROM analytics_team.user_wise_brokerage_daily_v2 
     WHERE to_char(date(order_date),'yyyy-mm') = to_char(current_date,'yyyy-mm')
     GROUP BY 1,2,3
     HAVING sum(mtf_interest)>0 OR sum(mtf_brokerage)>0) a
    LEFT JOIN 
    (SELECT party_code pc, sauda_date sd, SUM(ABS(mtfledbal)) AS fa
     FROM (
         SELECT *, ROW_NUMBER() OVER (PARTITION BY party_code, sauda_date ORDER BY sno DESC) AS rnk
         FROM dbo.tbl_mtf_data
     ) a
     WHERE rnk = 1
     GROUP BY 1,2
     HAVING to_char(sd,'yyyy-mm') = to_char(current_date,'yyyy-mm')
    ) b ON a.ucc = b.pc AND a.order_day = b.sd   -- updated join
    LEFT JOIN 
    (SELECT client_id AS user_id, date(good_till_days_date) AS order_day,
            count(DISTINCT exch_order_no) AS orders,
            sum(avg_traded_price*traded_qty) AS turnover
     FROM eq_summary.order_summary
     WHERE segment='E' AND traded_qty>0 AND product='F'
       AND to_char(date(good_till_days_date),'yyyy-mm') = to_char(current_date,'yyyy-mm')
     GROUP BY 1,2) c ON a.user_id = c.user_id AND a.order_day = c.order_day  -- updated join
    LEFT JOIN
    (SELECT user_id, date(readiness_date) AS mtf_ir_ready 
     FROM mf_paytmmoney.ir_users 
     WHERE sub_product='MTF' AND financial_product='EQUITY') d ON a.user_id = d.user_id
    LEFT JOIN 
    (SELECT client_id AS user_id, min(good_till_days_date::date) AS mtf_first_trade_date 
     FROM eq_summary.order_summary
     WHERE traded_qty>0 AND segment='E' AND product='F'
     GROUP BY client_id) e ON a.user_id = e.user_id
    LEFT JOIN 
    (SELECT * FROM (
         SELECT party_code, user_id, sauda_date, booksize,
                ROW_NUMBER() OVER (PARTITION BY party_code, CAST(sauda_date AS DATE) ORDER BY party_code) AS rnk
         FROM (
             SELECT equity_ucc AS party_code, NPT_client_id::VARCHAR AS user_id,
                    DATE(npt_archived_date) AS sauda_date, SUM(ABS(NPT_NET_val)) AS booksize
             FROM eq_mo_oms.net_position_table_archive sub
             LEFT JOIN mf_paytmmoney.user_onboarding_details u ON sub.NPT_client_id = u.user_id
             WHERE NPT_NET_QTY>0 AND NPT_Prod_id='F'
               AND to_char(DATE(npt_archived_date),'yyyy-mm') = to_char(current_date,'yyyy-mm')
             GROUP BY 1,2,3
             UNION ALL
             SELECT equity_ucc AS party_code, NPT_client_id::VARCHAR AS user_id,
                    DATE(current_date) AS sauda_date, SUM(ABS(NPT_NET_val)) AS booksize
             FROM eq_mo_oms.net_position_table sub
             LEFT JOIN mf_paytmmoney.user_onboarding_details u ON sub.NPT_client_id = u.user_id
             WHERE NPT_NET_QTY>0 AND NPT_Prod_id='F'
             GROUP BY 1,2,3
         ) x
     ) y
     WHERE rnk=1
       AND to_char(date(sauda_date),'yyyy-mm') = to_char(current_date,'yyyy-mm')
    ) f ON a.user_id = f.user_id AND a.order_day = f.sauda_date  -- updated join
),
latest_per_user AS (
    SELECT user_id, MAX(order_day) AS last_date   -- updated
    FROM base
    GROUP BY 1
),
user_level AS (
    SELECT
        b.user_id,
        b.ucc,
        b.ir_months,
        b.ftd_months,
        SUM(b.mtf_interest)                                                      AS total_interest,
        SUM(b.mtf_brokerage)                                                     AS total_brokerage,
        SUM(b.orders)                                                            AS total_orders,
        SUM(b.turnover)                                                          AS total_turnover,
        MAX(CASE WHEN b.order_day = l.last_date THEN b.fa END)                  AS fa,       -- updated
        MAX(CASE WHEN b.order_day = l.last_date THEN b.booksize END)            AS booksize  -- updated
    FROM base b
    JOIN latest_per_user l ON b.user_id = l.user_id
    GROUP BY 1,2,3,4
)

SELECT
    COUNT(DISTINCT user_id)                          AS total_users,
    ROUND(SUM(total_interest)    / 10000000.0, 2)   AS sum_interest_cr,
    ROUND(SUM(total_brokerage)   / 10000000.0, 2)   AS sum_brokerage_cr,
    SUM(total_orders)                                AS sum_orders,
    ROUND(SUM(total_turnover)    / 10000000.0, 2)   AS sum_turnover_cr,
    ROUND(SUM(fa)                / 10000000.0, 2)   AS sum_fa_cr,
    ROUND(SUM(booksize)          / 10000000.0, 2)   AS sum_booksize_cr
FROM user_level;


-- SELECT
--     COUNT(DISTINCT user_id)  AS total_users,
--     SUM(total_interest)      AS sum_interest,
--     SUM(total_brokerage)     AS sum_brokerage,
--     SUM(total_orders)        AS sum_orders,
--     SUM(total_turnover)      AS sum_turnover,
--     SUM(fa)                  AS sum_fa,
--     SUM(booksize)            AS sum_booksize
-- FROM user_level;

-- Redash query export
-- id: 22684
-- name: AG : ETF DTU FTD Month Split
-- created_at: 2026-05-21T17:59:36.900Z
-- updated_at: 2026-05-21T17:59:51.204Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH dtu_today AS (
    SELECT client_id,
           SUM(orders) AS total_orders,
           SUM(turnover) AS total_turnover,
           total_turnover / NULLIF(total_orders, 0) AS avg_order_value,
           1 AS traded_etf
    FROM (
        SELECT eq_client_id::varchar AS client_id,
               COUNT(DISTINCT eq_exch_order_no) AS orders,
               SUM(eq_avg_price * eq_total_traded_qty) AS turnover
        FROM eq_mo_oms.eq_orders
        WHERE eq_total_traded_qty > 0
          AND eq_cf_flag != '-1'
          AND eq_msg_code = '2222'
          AND eq_exch_instrument_type = 'ETF'
          AND eq_good_till_date::date = CURRENT_DATE
        GROUP BY 1
    ) a
    GROUP BY 1
),
ftd_base AS (
    SELECT client_id::varchar,
           MIN(good_till_days_date::date) AS ftd,
           TO_CHAR(ftd, 'yyyy-mm') AS ftd_mnth,
           CASE WHEN ftd_mnth = TO_CHAR(ADD_MONTHS(CURRENT_DATE, 0), 'yyyy-mm') THEN '             M0'
                WHEN ftd_mnth = TO_CHAR(ADD_MONTHS(CURRENT_DATE, -1), 'yyyy-mm') THEN '            M1'
                WHEN ftd_mnth = TO_CHAR(ADD_MONTHS(CURRENT_DATE, -2), 'yyyy-mm') THEN '           M2'
                WHEN ftd_mnth = TO_CHAR(ADD_MONTHS(CURRENT_DATE, -3), 'yyyy-mm') THEN '          M3'
                WHEN ftd_mnth = TO_CHAR(ADD_MONTHS(CURRENT_DATE, -4), 'yyyy-mm') THEN '         M4'
                WHEN ftd_mnth = TO_CHAR(ADD_MONTHS(CURRENT_DATE, -5), 'yyyy-mm') THEN '        M5'
                WHEN ftd_mnth = TO_CHAR(ADD_MONTHS(CURRENT_DATE, -6), 'yyyy-mm') THEN '       M6'
                WHEN ftd_mnth = TO_CHAR(ADD_MONTHS(CURRENT_DATE, -7), 'yyyy-mm') THEN '      M7'
                WHEN ftd_mnth = TO_CHAR(ADD_MONTHS(CURRENT_DATE, -8), 'yyyy-mm') THEN '     M8'
                WHEN ftd_mnth = TO_CHAR(ADD_MONTHS(CURRENT_DATE, -9), 'yyyy-mm') THEN '    M9'
                WHEN ftd_mnth = TO_CHAR(ADD_MONTHS(CURRENT_DATE, -10), 'yyyy-mm') THEN '   M10'
                WHEN ftd_mnth = TO_CHAR(ADD_MONTHS(CURRENT_DATE, -11), 'yyyy-mm') THEN '  M11'
                WHEN ftd_mnth IN (
                    TO_CHAR(ADD_MONTHS(CURRENT_DATE, -12), 'yyyy-mm'),
                    TO_CHAR(ADD_MONTHS(CURRENT_DATE, -13), 'yyyy-mm'),
                    TO_CHAR(ADD_MONTHS(CURRENT_DATE, -14), 'yyyy-mm'),
                    TO_CHAR(ADD_MONTHS(CURRENT_DATE, -15), 'yyyy-mm'),
                    TO_CHAR(ADD_MONTHS(CURRENT_DATE, -16), 'yyyy-mm'),
                    TO_CHAR(ADD_MONTHS(CURRENT_DATE, -17), 'yyyy-mm'),
                    TO_CHAR(ADD_MONTHS(CURRENT_DATE, -18), 'yyyy-mm'),
                    TO_CHAR(ADD_MONTHS(CURRENT_DATE, -19), 'yyyy-mm'),
                    TO_CHAR(ADD_MONTHS(CURRENT_DATE, -20), 'yyyy-mm'),
                    TO_CHAR(ADD_MONTHS(CURRENT_DATE, -21), 'yyyy-mm'),
                    TO_CHAR(ADD_MONTHS(CURRENT_DATE, -22), 'yyyy-mm'),
                    TO_CHAR(ADD_MONTHS(CURRENT_DATE, -23), 'yyyy-mm')
                ) THEN ' M12-M23'
                ELSE 'M24+'
           END AS ftd_m_mnth
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND exch_instrument_type = 'ETF'
    GROUP BY 1
)
SELECT ISNULL(ftd_m_mnth, '              D0') AS ftd_m_mnth,
       CASE WHEN total_orders = 1 THEN '1'
            WHEN total_orders = 2 THEN '2'
            WHEN total_orders > 2 AND total_orders <= 5 THEN '3-5'
            WHEN total_orders > 5 AND total_orders <= 10 THEN '6-10'
            WHEN total_orders > 10 AND total_orders <= 50 THEN '11-50'
            WHEN total_orders > 50 AND total_orders <= 100 THEN '51-100'
            ELSE '>100'
       END AS orders_range,
       CASE WHEN avg_order_value <= 10000 THEN 'A. <10,000'
            WHEN avg_order_value > 10000 AND avg_order_value <= 50000 THEN 'B. 10,001-50,000'
            WHEN avg_order_value > 50000 AND avg_order_value <= 100000 THEN 'C. 50,001-1 Lakh'
            WHEN avg_order_value > 100000 AND avg_order_value <= 10000000 THEN 'D. 1 Lakh-1 Cr'
            WHEN avg_order_value > 10000000 THEN 'E. 1 Cr & Above'
       END AS avg_order_value_range,
       COUNT(a.client_id) AS dtu
FROM dtu_today a
LEFT JOIN ftd_base b ON a.client_id = b.client_id
WHERE a.traded_etf = 1
GROUP BY 1, 2, 3
ORDER BY 1, 2, 3;

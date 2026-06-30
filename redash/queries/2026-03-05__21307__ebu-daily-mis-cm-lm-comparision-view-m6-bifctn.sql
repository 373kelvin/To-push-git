-- Redash query export
-- id: 21307
-- name: ebu_daily_mis_CM_LM_Comparision_view_m6_bifctn
-- created_at: 2026-03-04T18:03:33.207Z
-- updated_at: 2026-03-05T09:25:51.689Z
-- tags: (none)
-- categories: funnel
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--CREATE OR REPLACE VIEW ebu_daily_mis_CM_LM_Comparision_view_m6_bifctn AS (

SELECT 
    current_month.dates,
    current_month.user_type,
    current_month.stage,
    current_month.trading_day,
    current_month.traded      AS cm_traded,
    prior_month.traded        AS lm_traded

FROM

-- ==================== CURRENT MONTH ====================
(
    SELECT
        dates,
        user_type,
        stage,
        traded,
        DENSE_RANK() OVER (ORDER BY dates ASC) AS trading_day
    FROM (
        SELECT 
            DATE(mftd)                                                          AS dates,
            CASE WHEN user_type IS NULL THEN 'M0' ELSE user_type END            AS user_type,
            CASE WHEN stage     IS NULL THEN 'M0' ELSE stage     END            AS stage,
            COUNT(user_id)                                                      AS traded
        FROM (
            SELECT Y.user_id, stage, ltd, user_type, mftd
            FROM (
                SELECT 
                    client_id AS user_id,
                    CASE 
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -1), 'yyyy-mm') THEN 'm1'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -2), 'yyyy-mm') THEN 'm2'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -3), 'yyyy-mm') THEN 'm3'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -4), 'yyyy-mm') THEN 'm4'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -5), 'yyyy-mm') THEN 'm5'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -6), 'yyyy-mm') THEN 'm6'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()),  -1), 'yyyy-mm') THEN 'repeat'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()),  -2), 'yyyy-mm') THEN 'react_m2'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()),  -3), 'yyyy-mm') THEN 'react_m3'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()),  -4), 'yyyy-mm') THEN 'react_m4'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()),  -5), 'yyyy-mm') THEN 'react_m5'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()),  -6), 'yyyy-mm') THEN 'react_m6'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()),  -7), 'yyyy-mm') THEN 'react_m7'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()),  -8), 'yyyy-mm') THEN 'react_m8'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()),  -9), 'yyyy-mm') THEN 'react_m9'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -10), 'yyyy-mm') THEN 'react_m10'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -11), 'yyyy-mm') THEN 'react_m11'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -12), 'yyyy-mm') THEN 'react_m12'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') < TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -12), 'yyyy-mm') THEN 'dormant'
                    END AS stage,
                    ltd,
                    CASE 
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -1), 'yyyy-mm') THEN 'M1'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -2), 'yyyy-mm') THEN 'M2'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -3), 'yyyy-mm') THEN 'M3'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -4), 'yyyy-mm') THEN 'M4'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -5), 'yyyy-mm') THEN 'M5'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -6), 'yyyy-mm') THEN 'M6'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(GETDATE()),  -1), 'yyyy-mm') THEN 'repeat'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') <= TO_CHAR(ADD_MONTHS(DATE(GETDATE()),  -2), 'yyyy-mm')
                         AND TO_CHAR(ltd, 'yyyy-mm') >= TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -12), 'yyyy-mm') THEN 'Business_react'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') < TO_CHAR(ADD_MONTHS(DATE(GETDATE()), -12), 'yyyy-mm') THEN 'Dormant'
                    END AS user_type
                FROM (
                    SELECT 
                        client_id::VARCHAR AS client_id,
                        MIN(DATE(good_till_days_date)) AS ftd,
                        MAX(DATE(good_till_days_date)) AS ltd
                    FROM (
                        SELECT client_id, good_till_days_date, traded_qty FROM eq_summary.order_summary WHERE traded_qty > 0
                        UNION ALL
                        SELECT eq_client_id, eq_good_till_date, eq_total_traded_qty FROM eq_oms.eq_orders    WHERE eq_total_traded_qty > 0 AND eq_cf_flag != '-1' AND eq_msg_code = '2222'
                        UNION ALL
                        SELECT eq_client_id, eq_good_till_date, eq_total_traded_qty FROM eq_mo_oms.eq_orders WHERE eq_total_traded_qty > 0 AND eq_cf_flag != '-1' AND eq_msg_code = '2222'
                        UNION ALL
                        SELECT drv_client_id, drv_good_till_date, drv_total_traded_qty FROM eq_oms.drv_orders    WHERE drv_total_traded_qty > 0 AND drv_cf_flag != '-1' AND drv_msg_code = '2222'
                        UNION ALL
                        SELECT drv_client_id, drv_good_till_date, drv_total_traded_qty FROM eq_mo_oms.drv_orders WHERE drv_total_traded_qty > 0 AND drv_cf_flag != '-1' AND drv_msg_code = '2222'
                    )
                    WHERE traded_qty > 0
                      AND DATE(good_till_days_date) < DATE(TO_CHAR(ADD_MONTHS(DATE(GETDATE()), 0), 'yyyy-mm-01'))
                    GROUP BY 1
                )
            ) X
            RIGHT JOIN
            (
                SELECT 
                    client_id AS user_id,
                    MIN(DATE(good_till_days_date)) AS mftd
                FROM (
                    SELECT client_id, good_till_days_date, traded_qty FROM eq_summary.order_summary WHERE traded_qty > 0
                    UNION ALL
                    SELECT eq_client_id, eq_good_till_date, eq_total_traded_qty FROM eq_oms.eq_orders    WHERE eq_total_traded_qty > 0 AND eq_cf_flag != '-1' AND eq_msg_code = '2222'
                    UNION ALL
                    SELECT eq_client_id, eq_good_till_date, eq_total_traded_qty FROM eq_mo_oms.eq_orders WHERE eq_total_traded_qty > 0 AND eq_cf_flag != '-1' AND eq_msg_code = '2222'
                    UNION ALL
                    SELECT drv_client_id, drv_good_till_date, drv_total_traded_qty FROM eq_oms.drv_orders    WHERE drv_total_traded_qty > 0 AND drv_cf_flag != '-1' AND drv_msg_code = '2222'
                    UNION ALL
                    SELECT drv_client_id, drv_good_till_date, drv_total_traded_qty FROM eq_mo_oms.drv_orders WHERE drv_total_traded_qty > 0 AND drv_cf_flag != '-1' AND drv_msg_code = '2222'
                )
                WHERE traded_qty > 0
                  AND DATE(good_till_days_date) >= DATE(TO_CHAR(ADD_MONTHS(DATE(GETDATE()), 0), 'yyyy-mm-01'))
                  AND DATE(good_till_days_date) <= LAST_DAY(DATE(GETDATE()))
                GROUP BY 1
            ) Y ON X.user_id = Y.user_id
        )
        GROUP BY 1, 2, 3
    )
    ORDER BY 1, 2, 3
) AS current_month


LEFT JOIN


-- ==================== PRIOR MONTH ====================
(
    SELECT
        dates,
        user_type,
        stage,
        traded,
        DENSE_RANK() OVER (ORDER BY dates ASC) AS trading_day
    FROM (
        SELECT 
            CASE 
                WHEN DATE(mftd) = DATE('2024-11-01') THEN DATE('2024-11-04')  -- ⚙️ holiday fix
                ELSE DATE(mftd) 
            END                                                                 AS dates,
            CASE WHEN user_type IS NULL THEN 'M0' ELSE user_type END            AS user_type,
            CASE WHEN stage     IS NULL THEN 'M0' ELSE stage     END            AS stage,
            COUNT(user_id)                                                      AS traded
        FROM (
            SELECT Y.user_id, stage, ltd, user_type, mftd
            FROM (
                SELECT 
                    client_id AS user_id,
                    CASE 
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -1), 'yyyy-mm') THEN 'm1'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -2), 'yyyy-mm') THEN 'm2'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -3), 'yyyy-mm') THEN 'm3'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -4), 'yyyy-mm') THEN 'm4'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -5), 'yyyy-mm') THEN 'm5'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -6), 'yyyy-mm') THEN 'm6'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)),  -1), 'yyyy-mm') THEN 'repeat'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)),  -2), 'yyyy-mm') THEN 'react_m2'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)),  -3), 'yyyy-mm') THEN 'react_m3'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)),  -4), 'yyyy-mm') THEN 'react_m4'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)),  -5), 'yyyy-mm') THEN 'react_m5'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)),  -6), 'yyyy-mm') THEN 'react_m6'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)),  -7), 'yyyy-mm') THEN 'react_m7'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)),  -8), 'yyyy-mm') THEN 'react_m8'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)),  -9), 'yyyy-mm') THEN 'react_m9'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -10), 'yyyy-mm') THEN 'react_m10'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -11), 'yyyy-mm') THEN 'react_m11'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -12), 'yyyy-mm') THEN 'react_m12'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') < TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -12), 'yyyy-mm') THEN 'dormant'
                    END AS stage,
                    ltd,
                    CASE 
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -1), 'yyyy-mm') THEN 'M1'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -2), 'yyyy-mm') THEN 'M2'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -3), 'yyyy-mm') THEN 'M3'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -4), 'yyyy-mm') THEN 'M4'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -5), 'yyyy-mm') THEN 'M5'
                        WHEN TO_CHAR(ftd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -6), 'yyyy-mm') THEN 'M6'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') = TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)),  -1), 'yyyy-mm') THEN 'repeat'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') <= TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)),  -2), 'yyyy-mm')
                         AND TO_CHAR(ltd, 'yyyy-mm') >= TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -12), 'yyyy-mm') THEN 'Business_react'
                        WHEN TO_CHAR(ltd, 'yyyy-mm') < TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), -12), 'yyyy-mm') THEN 'Dormant'
                    END AS user_type
                FROM (
                    SELECT 
                        client_id::VARCHAR AS client_id,
                        MIN(DATE(good_till_days_date)) AS ftd,
                        MAX(DATE(good_till_days_date)) AS ltd
                    FROM (
                        SELECT client_id, good_till_days_date, traded_qty FROM eq_summary.order_summary WHERE traded_qty > 0
                        UNION ALL
                        SELECT eq_client_id, eq_good_till_date, eq_total_traded_qty FROM eq_oms.eq_orders    WHERE eq_total_traded_qty > 0 AND eq_cf_flag != '-1' AND eq_msg_code = '2222'
                        UNION ALL
                        SELECT eq_client_id, eq_good_till_date, eq_total_traded_qty FROM eq_mo_oms.eq_orders WHERE eq_total_traded_qty > 0 AND eq_cf_flag != '-1' AND eq_msg_code = '2222'
                        UNION ALL
                        SELECT drv_client_id, drv_good_till_date, drv_total_traded_qty FROM eq_oms.drv_orders    WHERE drv_total_traded_qty > 0 AND drv_cf_flag != '-1' AND drv_msg_code = '2222'
                        UNION ALL
                        SELECT drv_client_id, drv_good_till_date, drv_total_traded_qty FROM eq_mo_oms.drv_orders WHERE drv_total_traded_qty > 0 AND drv_cf_flag != '-1' AND drv_msg_code = '2222'
                    )
                    WHERE traded_qty > 0
                      AND DATE(good_till_days_date) < DATE(TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), 0), 'yyyy-mm-01'))
                    GROUP BY 1
                )
            ) X
            RIGHT JOIN
            (
                SELECT 
                    client_id AS user_id,
                    MIN(DATE(good_till_days_date)) AS mftd
                FROM (
                    SELECT client_id, good_till_days_date, traded_qty FROM eq_summary.order_summary WHERE traded_qty > 0
                    UNION ALL
                    SELECT eq_client_id, eq_good_till_date, eq_total_traded_qty FROM eq_oms.eq_orders    WHERE eq_total_traded_qty > 0 AND eq_cf_flag != '-1' AND eq_msg_code = '2222'
                    UNION ALL
                    SELECT eq_client_id, eq_good_till_date, eq_total_traded_qty FROM eq_mo_oms.eq_orders WHERE eq_total_traded_qty > 0 AND eq_cf_flag != '-1' AND eq_msg_code = '2222'
                    UNION ALL
                    SELECT drv_client_id, drv_good_till_date, drv_total_traded_qty FROM eq_oms.drv_orders    WHERE drv_total_traded_qty > 0 AND drv_cf_flag != '-1' AND drv_msg_code = '2222'
                    UNION ALL
                    SELECT drv_client_id, drv_good_till_date, drv_total_traded_qty FROM eq_mo_oms.drv_orders WHERE drv_total_traded_qty > 0 AND drv_cf_flag != '-1' AND drv_msg_code = '2222'
                )
                WHERE traded_qty > 0
                  AND DATE(good_till_days_date) >= DATE(TO_CHAR(ADD_MONTHS(DATE(ADD_MONTHS(GETDATE(), -1)), 0), 'yyyy-mm-01'))
                  AND DATE(good_till_days_date) <= LAST_DAY(DATE(ADD_MONTHS(GETDATE(), -1)))
                GROUP BY 1
            ) Y ON X.user_id = Y.user_id
        )
        GROUP BY 1, 2, 3
    )
  --  ORDER BY 1, 2, 3
) AS prior_month



ON  current_month.user_type   = prior_month.user_type
AND current_month.stage       = prior_month.stage
AND current_month.trading_day = prior_month.trading_day

ORDER BY 1, 2, 3

--);

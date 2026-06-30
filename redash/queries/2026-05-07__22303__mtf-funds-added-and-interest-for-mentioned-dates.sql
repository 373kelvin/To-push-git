-- Redash query export
-- id: 22303
-- name: MTF funds added and Interest for mentioned dates
-- created_at: 2026-05-07T14:55:05.520Z
-- updated_at: 2026-05-07T14:58:07.783Z
-- tags: (none)
-- categories: mtf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
/* corrected query */

WITH req_dates AS (
    SELECT DATE '2026-03-30' AS dt
    UNION ALL
    SELECT DATE '2026-04-30'
    UNION ALL
    SELECT DATE '2025-12-31'
),

/* funded amount day wise */
funded_base AS (
    SELECT 
        NPT_client_id::VARCHAR AS user_id,
        DATE(npt_archived_date) AS day,
        SUM(ABS(NPT_NET_val)) AS funded_amount
    FROM eq_mo_oms.net_position_table_archive sub
    WHERE 
        NPT_NET_QTY > 0
        AND NPT_Prod_id = 'F'
        AND DATE(npt_archived_date) IN (SELECT dt FROM req_dates)
    GROUP BY 1,2
),

live_base AS (
    SELECT 
        NPT_client_id::VARCHAR AS user_id,
        CURRENT_DATE AS day,
        SUM(ABS(NPT_NET_val)) AS funded_amount
    FROM eq_mo_oms.net_position_table sub
    WHERE 
        NPT_NET_QTY > 0
        AND NPT_Prod_id = 'F'
        AND CURRENT_DATE IN (SELECT dt FROM req_dates)
    GROUP BY 1,2
),

final_funded AS (
    SELECT * FROM funded_base
    UNION ALL
    SELECT * FROM live_base
),

/* map ucc from onboarding table */
user_map AS (
    SELECT 
        user_id::VARCHAR AS user_id,
        equity_ucc AS ucc
    FROM mf_paytmmoney.user_onboarding_details
),

/* mtf interest month wise */
interest_base AS (
    SELECT
        user_id::VARCHAR AS user_id,
        ucc,
        DATE_TRUNC('month', order_date)::DATE AS month_tag,
        SUM(mtf_interest) AS mtf_interest
    FROM analytics_team.user_wise_brokerage_daily_v2
    WHERE DATE_TRUNC('month', order_date)::DATE IN (
        DATE '2026-03-01',
        DATE '2026-04-01',
        DATE '2025-12-01'
    )
    GROUP BY 1,2,3
)

SELECT
    m.ucc,
    f.user_id,
    f.day,
    f.funded_amount,
    i.month_tag,
    COALESCE(i.mtf_interest,0) AS mtf_interest
FROM final_funded f
LEFT JOIN user_map m
    ON f.user_id = m.user_id
LEFT JOIN interest_base i
    ON f.user_id = i.user_id
   AND DATE_TRUNC('month', f.day)::DATE = i.month_tag
ORDER BY f.day DESC, m.ucc;

-- Redash query export
-- id: 22305
-- name: New Query
-- created_at: 2026-05-07T16:03:41.507Z
-- updated_at: 2026-05-07T16:03:41.507Z
-- tags: (none)
-- categories: mtf
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
/* 
Need month wise only

Given dates:
('2026-03-30', '2026-04-30', '2025-12-31')

Treat as months:
2026-03
2026-04
2025-12

Output:
ucc | month_tag | funded_amount | mtf_interest
*/

WITH req_months AS (
    SELECT DATE '2026-03-01' AS month_tag
    UNION ALL
    SELECT DATE '2026-04-01'
    UNION ALL
    SELECT DATE '2025-12-01'
),

/* funded amount from archive positions */
funded_archive AS (
    SELECT
        u.equity_ucc AS ucc,
        DATE_TRUNC('month', DATE(sub.npt_archived_date))::DATE AS month_tag,
        SUM(ABS(sub.NPT_NET_val)) AS funded_amount
    FROM eq_mo_oms.net_position_table_archive sub
    LEFT JOIN mf_paytmmoney.user_onboarding_details u
        ON sub.NPT_client_id::VARCHAR = u.user_id::VARCHAR
    WHERE sub.NPT_NET_QTY > 0
      AND sub.NPT_Prod_id = 'F'
      AND DATE_TRUNC('month', DATE(sub.npt_archived_date))::DATE IN (
          SELECT month_tag FROM req_months
      )
    GROUP BY 1,2
),

/* mtf interest */
interest_base AS (
    SELECT
        ucc,
        DATE_TRUNC('month', order_date)::DATE AS month_tag,
        SUM(mtf_interest) AS mtf_interest
    FROM analytics_team.user_wise_brokerage_daily_v2
    WHERE DATE_TRUNC('month', order_date)::DATE IN (
        SELECT month_tag FROM req_months
    )
    GROUP BY 1,2
),

final_base AS (
    SELECT
        COALESCE(f.ucc, i.ucc) AS ucc,
        COALESCE(f.month_tag, i.month_tag) AS month_tag,
        COALESCE(f.funded_amount,0) AS funded_amount,
        COALESCE(i.mtf_interest,0) AS mtf_interest
    FROM funded_archive f
    FULL JOIN interest_base i
        ON f.ucc = i.ucc
       AND f.month_tag = i.month_tag
)

SELECT *
FROM final_base
ORDER BY month_tag DESC, ucc;

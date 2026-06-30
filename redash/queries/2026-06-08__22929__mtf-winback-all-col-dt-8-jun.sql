-- Redash query export
-- id: 22929
-- name: MTF winback all col ( dt. 8 jun )
-- created_at: 2026-06-08T07:22:56.709Z
-- updated_at: 2026-06-08T09:08:14.362Z
-- tags: (none)
-- categories: retention, mtf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH max_dt AS (
    SELECT MAX(order_date::date) AS dt
    FROM analytics_team.user_wise_orders_daily_v2
),
base AS (
    SELECT *
    FROM (
        SELECT
            npt_client_id,
            npt_archived_date,
            npt_prod_id,
            npt_custom_symbol,
            npt_isin_code,
            npt_cost_price,
            npt_net_qty,
            b.ucc
        FROM eq_mo_oms.net_position_table_archive a
        LEFT JOIN (
            SELECT DISTINCT ucc, user_id
            FROM analytics_team.user_wise_orders_daily_v2
        ) b ON a.npt_client_id::varchar = b.user_id::varchar
        CROSS JOIN max_dt
        WHERE a.npt_prod_id = 'F'
          AND a.npt_archived_date::date = max_dt.dt
          AND npt_net_qty > 0
          AND npt_cost_price > 0
    ) a
    INNER JOIN (
        SELECT
            party_code,
            sauda_date,
            isin,
            MAX(curr_cl_rate) AS curr_cl_rate
        FROM dbo.tbl_mtf_data
        CROSS JOIN max_dt
        WHERE sauda_date::date = max_dt.dt
        GROUP BY party_code, sauda_date, isin
    ) b
        ON a.ucc = b.party_code
       AND a.npt_isin_code = b.isin
),
pnl AS (
    SELECT
        ucc,
        COUNT(CASE WHEN (npt_net_qty * curr_cl_rate) < (npt_cost_price * npt_net_qty)  THEN 1 END) AS loss_count,
        COUNT(CASE WHEN (npt_net_qty * curr_cl_rate) >= (npt_cost_price * npt_net_qty) THEN 1 END) AS profit_count,
        SUM(CASE WHEN (npt_net_qty * curr_cl_rate) < (npt_cost_price * npt_net_qty)
                 THEN (npt_net_qty * curr_cl_rate) - (npt_cost_price * npt_net_qty) END) AS curr_loss_amt,
        SUM(CASE WHEN (npt_net_qty * curr_cl_rate) >= (npt_cost_price * npt_net_qty)
                 THEN (npt_net_qty * curr_cl_rate) - (npt_cost_price * npt_net_qty) END) AS curr_profit_amt
    FROM base
    GROUP BY ucc
),
mtf_trade_dates AS (
    SELECT
        user_id,
        ucc,
        order_date,
        ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY order_date DESC) AS rn
    FROM analytics_team.user_wise_orders_daily_v2
    WHERE mtf_orders > 0
),
mtf_reactivation AS (
    SELECT
        user_id,
        ucc,
        MAX(CASE WHEN rn = 1 THEN order_date END) AS last_mtf_trade_date,
        MAX(CASE WHEN rn = 2 THEN order_date END) AS second_last_mtf_trade_date
    FROM mtf_trade_dates
    WHERE rn <= 2
    GROUP BY 1, 2
),
mtf_summary AS (
    SELECT
        user_id,
        ucc,
        SUM(CASE WHEN mtf_orders > 0 AND order_date >= CURRENT_DATE - 90  THEN mtf_orders ELSE 0 END) AS mtf_orders_last_90d,
        SUM(CASE WHEN mtf_orders > 0 AND order_date >= CURRENT_DATE - 365 THEN mtf_orders ELSE 0 END) AS mtf_orders_last_365d
    FROM analytics_team.user_wise_orders_daily_v2
    GROUP BY 1, 2
    HAVING SUM(mtf_orders) > 0
),
brokerage_summary AS (
    SELECT
        user_id,
        ucc,
        SUM(COALESCE(mtf_brokerage, 0)) AS total_mtf_brokerage,
        SUM(COALESCE(mtf_interest, 0))   AS total_mtf_interest
    FROM analytics_team.user_wise_brokerage_daily_v2
    GROUP BY 1, 2
),
visit_summary AS (
    SELECT
        user_id,
        MAX(created_at::date) AS last_visit_date,
        COUNT(DISTINCT CASE WHEN created_at::date >= CURRENT_DATE - 30 THEN created_at::date END) AS visit_days_last_30d
    FROM pf_analytics.user_activity_track
    GROUP BY 1
),
reactivation_final AS (
    SELECT
        user_id,
        ucc,
        last_mtf_trade_date,
        second_last_mtf_trade_date,
        mtf_gap_days,
        mtf_reactivation_flag,
        mtf_orders_last_90d,
        mtf_orders_last_365d,
        total_mtf_brokerage,
        total_mtf_interest,
        total_mtf_revenue,
        ROUND(PERCENT_RANK() OVER (ORDER BY total_mtf_revenue) * 100, 2) AS mtf_revenue_percentile_rank,
        CASE WHEN PERCENT_RANK() OVER (ORDER BY total_mtf_revenue) >= 0.75 THEN 1 ELSE 0 END AS mtf_rev_p75_flag,
        last_visit_date,
        visit_days_last_30d,
        ROUND(PERCENT_RANK() OVER (ORDER BY visit_days_last_30d) * 100, 2) AS visit_percentile_rank,
        CASE WHEN PERCENT_RANK() OVER (ORDER BY visit_days_last_30d) >= 0.50 THEN 1 ELSE 0 END AS mtf_visit_p50_flag,
        recent_login_flag
    FROM (
        SELECT
            m.user_id,
            m.ucc,
            r.last_mtf_trade_date,
            r.second_last_mtf_trade_date,
            DATEDIFF(day, r.second_last_mtf_trade_date, r.last_mtf_trade_date) AS mtf_gap_days,
            CASE
                WHEN r.second_last_mtf_trade_date IS NOT NULL
                 AND DATEDIFF(day, r.second_last_mtf_trade_date, r.last_mtf_trade_date) >= 90
                THEN 1 ELSE 0
            END AS mtf_reactivation_flag,
            m.mtf_orders_last_90d,
            m.mtf_orders_last_365d,
            b.total_mtf_brokerage,
            b.total_mtf_interest,
            COALESCE(b.total_mtf_brokerage, 0) + COALESCE(b.total_mtf_interest, 0) AS total_mtf_revenue,
            v.last_visit_date,
            v.visit_days_last_30d,
            CASE WHEN DATEDIFF(day, v.last_visit_date, CURRENT_DATE) <= 14 THEN 1 ELSE 0 END AS recent_login_flag
        FROM mtf_summary m
        LEFT JOIN mtf_reactivation  r ON m.user_id = r.user_id AND m.ucc = r.ucc
        LEFT JOIN brokerage_summary b ON m.user_id = b.user_id AND m.ucc = b.ucc
        LEFT JOIN visit_summary     v ON m.user_id = v.user_id
    ) x
)
SELECT
    rf.*,
    p.loss_count,
    p.profit_count,
    p.curr_loss_amt,
    p.curr_profit_amt
    --PERCENT_RANK() OVER (ORDER BY rf.visit_days_last_30d) AS visit_percentile_rank
   -- ROUND(PERCENT_RANK() OVER (ORDER BY rf.visit_days_last_30d) * 100, 2) AS visit_percentile_rank
    --rf.visit_days_last_30d/31
FROM reactivation_final rf
LEFT JOIN pnl p ON rf.ucc = p.ucc

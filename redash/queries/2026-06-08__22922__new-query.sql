-- Redash query export
-- id: 22922
-- name: New Query
-- created_at: 2026-06-08T06:02:30.881Z
-- updated_at: 2026-06-08T06:02:30.881Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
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
)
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

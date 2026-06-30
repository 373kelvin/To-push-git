-- Redash query export
-- id: 22920
-- name: New Query
-- created_at: 2026-06-08T05:05:40.944Z
-- updated_at: 2026-06-08T05:05:40.944Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH max_dt AS (
   SELECT MAX(order_date::date) AS dt
FROM analytics_team.user_wise_orders_daily_v2
-- WHERE order_date::date < (
--     SELECT MAX(order_date::date)
--     FROM analytics_team.user_wise_orders_daily_v2
--)
)

SELECT *
FROM (
    SELECT
        npt_client_id,
        npt_archived_date,
        --sauda_date,
        npt_prod_id,
        npt_custom_symbol,
        npt_isin_code,
        npt_cost_price,
        npt_net_qty,
        b.ucc
    FROM eq_mo_oms.net_position_table_archive a
    LEFT JOIN (
        SELECT DISTINCT
            ucc,
            user_id
        FROM analytics_team.user_wise_orders_daily_v2
    ) b
        ON a.npt_client_id::varchar = b.user_id::varchar
    CROSS JOIN max_dt
    WHERE a.npt_prod_id = 'F'
      AND a.npt_archived_date::date = max_dt.dt
      and npt_net_qty >0
      and npt_cost_price >0
    --  AND b.ucc = 'AZ435694'
) a
LEFT JOIN (
    SELECT
        party_code,
        sauda_date,
        isin,
        qty,
        --cl_rate,
        curr_cl_rate,
        qty * curr_cl_rate AS mtf_holding_aum
    FROM dbo.tbl_mtf_data
    CROSS JOIN max_dt
    ---WHERE party_code = 'AZ435694'
      where sauda_date::date = max_dt.dt
) b
    ON a.ucc = b.party_code
   AND a.npt_isin_code = b.isin;

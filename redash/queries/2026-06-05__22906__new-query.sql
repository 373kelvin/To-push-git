-- Redash query export
-- id: 22906
-- name: New Query
-- created_at: 2026-06-05T20:33:56.995Z
-- updated_at: 2026-06-05T20:33:56.995Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH max_dt AS (
    SELECT MAX(order_date)::date AS dt
    FROM analytics_team.user_wise_orders_daily_v2
)

SELECT *
FROM (
    SELECT
        npt_client_id,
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
      AND b.ucc = 'AZ435694'
) a
LEFT JOIN (
    SELECT
        party_code,
        isin,
        qty,
        curr_cl_rate,
        qty * curr_cl_rate AS mtf_holding_aum
    FROM dbo.tbl_mtf_data
    CROSS JOIN max_dt
    WHERE party_code = 'AZ435694'
      AND sauda_date::date = max_dt.dt
) b
    ON a.ucc = b.party_code
   AND a.npt_isin_code = b.isin;

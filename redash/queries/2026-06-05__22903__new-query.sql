-- Redash query export
-- id: 22903
-- name: New Query
-- created_at: 2026-06-05T11:22:58.870Z
-- updated_at: 2026-06-05T20:33:06.459Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH ucc_user_mapping AS (
    SELECT DISTINCT
        ucc,
        user_id
    FROM analytics_team.user_wise_orders_daily_v2
),

mtf_positions AS (
    SELECT
        party_code,
        isin,
        MIN(sauda_date) AS first_seen,
        MAX(sauda_date) AS last_seen,
        DATEDIFF(day, MIN(sauda_date), MAX(sauda_date)) AS holding_days
    FROM dbo.tbl_mtf_data
    WHERE qty > 0
    GROUP BY
        party_code,
        isin
),

position_pnl AS (
    SELECT
        p.party_code,
        u.user_id,
        p.isin,
        p.holding_days,
        n.npt_cost_price,
        l.cl_rate AS exit_price,

        CASE
            WHEN l.cl_rate > n.npt_cost_price THEN 'PROFIT'
            WHEN l.cl_rate < n.npt_cost_price THEN 'LOSS'
            ELSE 'BREAKEVEN'
        END AS pnl_flag

    FROM mtf_positions p

    JOIN ucc_user_mapping u
        ON p.party_code = u.ucc

    JOIN dbo.tbl_mtf_data l
        ON p.party_code = l.party_code
       AND p.isin = l.isin
       AND p.last_seen = l.sauda_date

    JOIN eq_mo_oms.net_position_table_archive n
        ON u.user_id = n.npt_client_id
       AND p.isin = n.npt_isin_code
       AND CAST(p.last_seen AS DATE) = CAST(n.npt_archived_date AS DATE)
)

SELECT
    user_id,
    party_code AS ucc,

    AVG(holding_days * 1.0) AS avg_holding_days,
    COUNT(*) AS total_mtf_positions,

    COUNT(CASE WHEN pnl_flag = 'PROFIT' THEN 1 END) AS profit_count,
    COUNT(CASE WHEN pnl_flag = 'LOSS' THEN 1 END) AS loss_count,
    COUNT(CASE WHEN pnl_flag = 'BREAKEVEN' THEN 1 END) AS breakeven_count,

    ROUND(
        100.0 * COUNT(CASE WHEN pnl_flag = 'PROFIT' THEN 1 END)
        / NULLIF(COUNT(*), 0),
        2
    ) AS win_rate_pct

FROM position_pnl
--where ucc = 'AZ435694'
GROUP BY
    user_id,
    party_code
ORDER BY avg_holding_days DESC;

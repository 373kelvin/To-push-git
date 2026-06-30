-- Redash query export
-- id: 22905
-- name: New Query
-- created_at: 2026-06-05T20:33:16.233Z
-- updated_at: 2026-06-05T20:33:16.233Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
(SELECT
    npt_client_id,npt_prod_id,npt_custom_symbol,npt_isin_code,npt_cost_price, npt_net_qty,
    b.ucc
FROM eq_mo_oms.net_position_table_archive a
LEFT JOIN (
    SELECT DISTINCT
        ucc,
        user_id
    FROM analytics_team.user_wise_orders_daily_v2
) b
    ON a.npt_client_id::varchar = b.user_id::varchar
WHERE a.npt_prod_id = 'F'
and npt_archived_date::date = current_date -1
  AND b.ucc = 'AZ435694') a
  
  left join (select party_code,isin,qty,curr_cl_rate, qty* curr_cl_rate as mtf_holding_aum
from dbo.tbl_mtf_data
--where party_code = 'AZ435694'
where sauda_date::date = current_date-1) b

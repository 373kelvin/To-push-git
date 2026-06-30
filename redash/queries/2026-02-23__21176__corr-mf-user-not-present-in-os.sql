-- Redash query export
-- id: 21176
-- name: corr mf user not present in OS
-- created_at: 2026-02-20T05:24:28.150Z
-- updated_at: 2026-02-23T04:03:27.065Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- first trade mf user not existing in order summary table 

SELECT COUNT(*) AS mf_first_dec_not_in_eq
FROM (
    SELECT m.pm_user_id
    FROM mf_transaction.mf_transaction m
    GROUP BY m.pm_user_id
    HAVING MIN(m.purchase_date) >= '2025-12-01'
       AND MIN(m.purchase_date) <  '2026-01-01'
) mf_dec_users
WHERE NOT EXISTS (
    SELECT 1
    FROM eq_summary.order_summary o
    WHERE o.client_id = mf_dec_users.pm_user_id
);

-- Redash query export
-- id: 21164
-- name: DEC users product trade min date for jan 2026
-- created_at: 2026-02-19T09:59:03.885Z
-- updated_at: 2026-02-19T11:12:22.845Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH dec_users AS (
    SELECT client_id AS user_id
    FROM eq_summary.order_summary a 
    left join mf_transaction.mf_transaction b
    on a.client_id = b.pm_user_id
    WHERE traded_qty > 0

    GROUP BY client_id
    HAVING MIN(good_till_days_date) >= '2025-12-01'
       AND MIN(good_till_days_date) <  '2026-01-01'
      
)

SELECT 
    d.user_id,

    MIN(m.purchase_date)::date AS mf_jan,

    MIN(CASE WHEN o.segment = 'E' 
             THEN o.good_till_days_date END)::date AS eq_jan,

    MIN(CASE WHEN o.segment = 'D' 
             THEN o.good_till_days_date END)::date AS fo_jan,

    MIN(CASE WHEN o.product = 'F' 
             THEN o.good_till_days_date END)::date AS mtf_jan

FROM dec_users d

LEFT JOIN mf_transaction.mf_transaction m
       ON d.user_id = m.pm_user_id
       AND m.purchase_date >= '2026-01-01'
       AND m.purchase_date <  '2026-02-01'

LEFT JOIN eq_summary.order_summary o
       ON d.user_id = o.client_id
       AND o.traded_qty > 0
       AND o.good_till_days_date >= '2026-01-01'
       AND o.good_till_days_date <  '2026-02-01'

GROUP BY d.user_id
ORDER BY d.user_id;

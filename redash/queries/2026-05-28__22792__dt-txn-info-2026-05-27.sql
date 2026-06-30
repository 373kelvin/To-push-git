-- Redash query export
-- id: 22792
-- name: dt_txn_info_2026_05_27
-- created_at: 2026-05-28T13:55:53.031Z
-- updated_at: 2026-05-28T20:06:02.112Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH ucc AS (
    SELECT DISTINCT
        user_id::VARCHAR AS user_id,
        equity_ucc::VARCHAR AS equity_ucc
    FROM mf_paytmmoney.user_onboarding_details
),

ledger AS (
    SELECT
        n.user_id AS user_id,
        m.vdt_running_bal::BIGINT AS ledger
    FROM (
        SELECT
            ucc,
            vdt_running_bal,
            ROW_NUMBER() OVER (
                PARTITION BY ucc
                ORDER BY voucher_date DESC, sno DESC
            ) AS rnk
        FROM dbo.ledger_staging_new
    ) m
    JOIN ucc n
        ON m.ucc::VARCHAR = n.equity_ucc
    WHERE m.rnk = 1
)

SELECT
    a.user_id,
    c.equity_ucc,
    a.amount,
    l.ledger
FROM analytics_team.dt_txn_info_2026_05_27 a
LEFT JOIN ledger l
    ON a.user_id::VARCHAR = l.user_id
left join ucc c
    on a.user_id = c.user_id

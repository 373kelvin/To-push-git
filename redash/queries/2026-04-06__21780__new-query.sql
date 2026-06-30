-- Redash query export
-- id: 21780
-- name: New Query
-- created_at: 2026-04-06T08:53:22.366Z
-- updated_at: 2026-04-06T08:53:22.366Z
-- tags: (none)
-- categories: payments
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH sip_payments AS (
    SELECT
        a.client_id,
        a.sip_id,
        a.frequency,
        a.sip_type,
        b.order_id,
        b.failure_reason,
        b.order_creation_status,
        b.created_at                            AS order_created_at,
        f.fms_status,
        f.fms_error_code,
        f.approved_amount,
        ROW_NUMBER() OVER (
            PARTITION BY a.sip_id
            ORDER BY b.created_at DESC
        )                                       AS payment_rank
    FROM eq_fo.sip_instruction a
    INNER JOIN eq_fo.sip_order b               -- changed to INNER JOIN: drops sip_ids with no orders
        ON a.sip_id = b.sip_id
    INNER JOIN (
        SELECT
            customer_id,
            DATE(created_at)        AS fms_date,
            approved_amount,
            fms_status,
            fms_error_code,
            ROW_NUMBER() OVER (
                PARTITION BY customer_id, DATE(created_at)
                ORDER BY created_at DESC
            ) AS rn
        FROM eq_fms.fms_txn
        WHERE fms_status IN ('F', 'P', 'R')    -- push filter early, only scan failures
    ) f
        ON  a.client_id         = f.customer_id
        AND DATE(b.created_at)  = f.fms_date
        AND f.rn                = 1
    WHERE a.frequency IN ('WEEKLY', 'MONTHLY')
      AND b.created_at IS NOT NULL
),

flagged AS (
    SELECT *,
        1                                       AS is_failed  -- all rows are failures now
    FROM sip_payments
),

islands AS (
    SELECT *,
        payment_rank - ROW_NUMBER() OVER (
            PARTITION BY sip_id
            ORDER BY payment_rank
        )                                       AS streak_group
    FROM flagged
),

streaks AS (
    SELECT
        sip_id,
        streak_group,
        COUNT(*)                                AS consecutive_count,
        MIN(order_created_at)                   AS streak_start,
        MAX(order_created_at)                   AS streak_end
    FROM islands
    GROUP BY sip_id, streak_group
),

failed_users AS (
    SELECT DISTINCT sip_id
    FROM streaks
    WHERE consecutive_count >= 5
)

SELECT
    p.client_id,
    p.sip_id,
    p.frequency,
    p.sip_type,
    p.order_id,
    p.payment_rank,
    p.order_created_at,
    p.fms_status,
    p.fms_error_code,
    p.approved_amount,
    p.order_creation_status,
    p.failure_reason
FROM flagged p
INNER JOIN failed_users f
    ON p.sip_id = f.sip_id
ORDER BY p.client_id, p.sip_id, p.payment_rank;

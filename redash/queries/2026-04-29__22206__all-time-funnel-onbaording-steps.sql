-- Redash query export
-- id: 22206
-- name: all time funnel onbaording steps
-- created_at: 2026-04-29T10:24:44.941Z
-- updated_at: 2026-04-29T10:37:14.773Z
-- tags: (none)
-- categories: onboarding, funnel
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH agg AS (
    SELECT
        COUNT(DISTINCT user_id) AS signups,

        COUNT(DISTINCT CASE WHEN esign_date IS NOT NULL THEN user_id END) AS esigns,

        COUNT(DISTINCT CASE WHEN all_docs_submitted IS NOT NULL THEN user_id END) AS all_docs_submitted,
        COUNT(DISTINCT CASE WHEN all_docs_verfied IS NOT NULL THEN user_id END) AS all_docs_verified,

        COUNT(DISTINCT CASE WHEN pan_verified_date IS NOT NULL THEN user_id END) AS pan_verified,
        COUNT(DISTINCT CASE WHEN aadhar_verified_date IS NOT NULL THEN user_id END) AS aadhar_verified,

        COUNT(DISTINCT CASE WHEN ir_ready IS NOT NULL THEN user_id END) AS ir_ready,
        COUNT(DISTINCT CASE WHEN fo_ir_ready IS NOT NULL THEN user_id END) AS fo_ir_ready,

        COUNT(DISTINCT CASE WHEN funds_add_date IS NOT NULL THEN user_id END) AS funded_users,

        COUNT(DISTINCT CASE WHEN first_trade_date IS NOT NULL THEN user_id END) AS traded_users,
        COUNT(DISTINCT CASE WHEN eq_first_trade_date IS NOT NULL THEN user_id END) AS eq_traded_users,
        COUNT(DISTINCT CASE WHEN fo_first_trade_date IS NOT NULL THEN user_id END) AS fo_traded_users,

        COUNT(DISTINCT CASE WHEN first_mf_transacted IS NOT NULL THEN user_id END) AS mf_users,

        COUNT(DISTINCT CASE WHEN status = 'ACTIVE' THEN user_id END) AS active_users,
        COUNT(DISTINCT CASE 
            WHEN status IN ('DORMANT_REVOKED','DORMANCY_IN_PROGRESS') 
            THEN user_id 
        END) AS dormant_users

    FROM analytics_team.user_wise_onboarding
)

SELECT 'signups'              AS metric, signups              AS value FROM agg
UNION ALL
SELECT 'esigns',              esigns              FROM agg
UNION ALL
SELECT 'all_docs_submitted',  all_docs_submitted  FROM agg
UNION ALL
SELECT 'all_docs_verified',   all_docs_verified   FROM agg
UNION ALL
SELECT 'pan_verified',        pan_verified        FROM agg
UNION ALL
SELECT 'aadhar_verified',     aadhar_verified     FROM agg
UNION ALL
SELECT 'ir_ready',            ir_ready            FROM agg
UNION ALL
SELECT 'fo_ir_ready',         fo_ir_ready         FROM agg
UNION ALL
SELECT 'funded_users',        funded_users        FROM agg
UNION ALL
SELECT 'traded_users',        traded_users        FROM agg
UNION ALL
SELECT 'eq_traded_users',     eq_traded_users     FROM agg
UNION ALL
SELECT 'fo_traded_users',     fo_traded_users     FROM agg
UNION ALL
SELECT 'mf_users',            mf_users            FROM agg
UNION ALL
SELECT 'active_users',        active_users        FROM agg
UNION ALL
SELECT 'dormant_users',       dormant_users       FROM agg;

-- Redash query export
-- id: 22617
-- name: user  - full tnc history
-- created_at: 2026-05-20T09:53:36.849Z
-- updated_at: 2026-05-20T09:55:14.058Z
-- tags: agentic, user_tnc_accept, user-profile
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 18
-- description: Full TnC acceptance history for user_id 165799508. Registered Oct 1, 2025. Highly active user — 103 rows, 44-day consecutive daily streak (Apr 7 - May 20 2026). Primarily Android, occasional web and paytm-android. Uses id >= 160000000 as lower bound to leverage user_id index efficiently.
SELECT
    id,
    tnc_id,
    created_at,
    use_case,
    platform
FROM mf_paytmmoney.user_tnc_accept
WHERE user_id = 165799508
  AND id >= 160000000
ORDER BY created_at

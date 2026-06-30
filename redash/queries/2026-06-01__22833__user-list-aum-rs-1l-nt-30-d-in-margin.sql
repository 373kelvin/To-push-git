-- Redash query export
-- id: 22833
-- name: user list aum>= Rs 1L NT 30 D in MARGIN
-- created_at: 2026-06-01T10:44:37.585Z
-- updated_at: 2026-06-01T10:52:57.600Z
-- tags: (none)
-- categories: mtf, mf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT DISTINCT e.user_id , e.eq_aum
FROM analytics_team.ever_traded_users_behavoiour4 e

LEFT JOIN (
    SELECT DISTINCT client_id
    FROM eq_fo_margin_pledge.pledge_request
    WHERE internal_status = 7
      AND created_time::date >= CURRENT_DATE - 30
) p
ON e.user_id = p.client_id

LEFT JOIN (
    SELECT DISTINCT client_id
    FROM eq_fo_margin_pledge.unpledge_request
    WHERE status IN (3)
      AND created_time::date >= CURRENT_DATE - 30
) up
ON e.user_id = up.client_id

WHERE e.eq_aum >=100000
  AND p.client_id IS NULL
  AND up.client_id IS NULL;

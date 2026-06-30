-- Redash query export
-- id: 22286
-- name: EBU last vist in 3mon non MTU , eq AUM
-- created_at: 2026-05-07T10:11:08.769Z
-- updated_at: 2026-05-07T10:11:08.769Z
-- tags: (none)
-- categories: mf
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT
    user_id,
    last_visited_date,
    eq_aum,
    last_trade_date
FROM analytics_team.ever_traded_users_behavoiour4
WHERE last_visited_date >= DATE_TRUNC('month', CURRENT_DATE) - INTERVAL '2 month'
  AND last_visited_date < DATE_TRUNC('month', CURRENT_DATE) + INTERVAL '1 month'
  AND COALESCE(eq_aum, 0) > 0
  AND (
        last_trade_date IS NULL
        OR DATE_TRUNC('month', last_trade_date) <> DATE_TRUNC('month', CURRENT_DATE)
      );

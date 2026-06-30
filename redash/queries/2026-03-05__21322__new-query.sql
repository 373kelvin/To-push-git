-- Redash query export
-- id: 21322
-- name: New Query
-- created_at: 2026-03-05T12:17:38.569Z
-- updated_at: 2026-03-05T12:17:38.569Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
--select * from analytics_team.ebu_base_mom_v4
--where months >= last_month

SELECT 
FROM analytics_team.ebu_base_mom_v4
WHERE months >= TO_CHAR(ADD_MONTHS(DATE_TRUNC('month', GETDATE()), -1), 'yyyy-mm')

mis_data AS (
    SELECT
        CASE
            WHEN user_type = 'Business_react' THEN 'react'
            WHEN user_type = 'Dormant'        THEN 'dormant'
            WHEN user_type = 'repeat'         THEN 'repeat'
            ELSE user_type
        END                             AS user_type,
        COUNT(DISTINCT trading_day)     AS trading_days,
        SUM(cm_traded)                  AS cm_traded_td,
        SUM(lm_traded)                  AS lm_traded_td
    FROM ebu_daily_mis_CM_LM_Comparision_view_m6_bifctn
    GROUP BY 1
),

-- Redash query export
-- id: 21320
-- name: New Query
-- created_at: 2026-03-05T11:58:19.174Z
-- updated_at: 2026-03-05T11:58:19.174Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH

-- ⚙️ CHANGE ONLY THIS to switch months
target_month AS (SELECT '2026-03' AS month),

cm_month AS (SELECT (SELECT month FROM target_month) AS month),
lm_month AS (SELECT TO_CHAR(ADD_MONTHS(TO_DATE((SELECT month FROM target_month), 'yyyy-mm'), -1), 'yyyy-mm') AS month),

-- calling  m6_bifctn view ONCE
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

-- ✅ Call ebu_base_mom_v4 ONCE
base_counts AS (
    SELECT
        ebu_base_type                   AS user_type,
        COUNT(DISTINCT CASE WHEN months = (SELECT month FROM cm_month)
              THEN user_id END)         AS cm_base,
        COUNT(DISTINCT CASE WHEN months = (SELECT month FROM lm_month)
              THEN user_id END)         AS lm_base
    FROM analytics_team.ebu_base_mom_v4
    WHERE months IN (
        (SELECT month FROM cm_month),
        (SELECT month FROM lm_month)
    )
    GROUP BY 1
),

-- ✅ Call user_activity_track ONCE — grouped by user_type + months to avoid fanout
visits AS (
    SELECT
        v4.ebu_base_type                AS user_type,
        v4.months                       AS months,
        COUNT(DISTINCT CASE
            WHEN DATE(uat.created_at) >= DATE((SELECT month FROM cm_month) || '-01')
             AND DATE(uat.created_at) <= DATE((SELECT month FROM target_month) || '-' || 
                 TO_CHAR(LAST_DAY(TO_DATE((SELECT month FROM target_month), 'yyyy-mm')), 'dd'))
            THEN uat.user_id END)       AS cm_users_visited_td,
        COUNT(DISTINCT CASE
            WHEN DATE(uat.created_at) >= DATE((SELECT month FROM lm_month) || '-01')
             AND DATE(uat.created_at) <= LAST_DAY(TO_DATE((SELECT month FROM lm_month), 'yyyy-mm'))
            THEN uat.user_id END)       AS lm_users_visited_td
    FROM pf_analytics.user_activity_track uat
    JOIN analytics_team.ebu_base_mom_v4 v4
      ON uat.user_id::VARCHAR = v4.user_id::VARCHAR
     AND v4.months IN (
         (SELECT month FROM cm_month),
         (SELECT month FROM lm_month)
     )
    WHERE DATE(uat.created_at) >= DATE((SELECT month FROM lm_month) || '-01')
      AND DATE(uat.created_at) <= LAST_DAY(TO_DATE((SELECT month FROM target_month), 'yyyy-mm'))
    GROUP BY 1, 2
),

-- ✅ Pivot visits — one row per user_type, no double counting
visits_pivot AS (
    SELECT
        user_type,
        SUM(CASE WHEN months = (SELECT month FROM cm_month)
            THEN cm_users_visited_td ELSE 0 END)    AS cm_users_visited_td,
        SUM(CASE WHEN months = (SELECT month FROM lm_month)
            THEN lm_users_visited_td ELSE 0 END)    AS lm_users_visited_td
    FROM visits
    GROUP BY 1
)

-- ✅ Final output
SELECT
    (SELECT month FROM cm_month)            AS month,
    bc.user_type,
    bc.cm_base,
    md.trading_days                         AS cm_trading_days,
    COALESCE(vp.cm_users_visited_td, 0)     AS cm_users_visited_td,
    COALESCE(md.cm_traded_td, 0)            AS cm_traded_td,
    bc.lm_base,
    COALESCE(vp.lm_users_visited_td, 0)     AS lm_users_visited_td,
    COALESCE(md.lm_traded_td, 0)            AS lm_traded_td

FROM base_counts bc
LEFT JOIN mis_data      md  ON bc.user_type = md.user_type
LEFT JOIN visits_pivot  vp  ON bc.user_type = vp.user_type

ORDER BY bc.user_type;

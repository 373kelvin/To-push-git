-- Redash query export
-- id: 22312
-- name: ir but not traded with ebu_base , state , intent
-- created_at: 2026-05-08T05:31:58.536Z
-- updated_at: 2026-05-08T05:40:51.702Z
-- tags: (none)
-- categories: onboarding
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- parameters: cohort
WITH ebu_base AS (
    SELECT 
        user_id,
        CASE 
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 0  THEN 'M0'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 1  THEN 'M1'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 2  THEN 'M2'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 3  THEN 'M3'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 4  THEN 'M4'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 5  THEN 'M5'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 6  THEN 'M6'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 7  THEN 'M7'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 8  THEN 'M8'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 9  THEN 'M9'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 10 THEN 'M10'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 11 THEN 'M11'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 12 THEN 'M12'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 13 THEN 'M13'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 14 THEN 'M14'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 15 THEN 'M15'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 16 THEN 'M16'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 17 THEN 'M17'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 18 THEN 'M18'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 19 THEN 'M19'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 20 THEN 'M20'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 21 THEN 'M21'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 22 THEN 'M22'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 23 THEN 'M23'
            WHEN DATEDIFF('month', ir_ready::date, CURRENT_DATE) = 24 THEN 'M24'
            ELSE 'M24+'
        END AS ebu_base_type
    FROM analytics_team.user_wise_onboarding
    WHERE ir_ready IS NOT NULL
)

SELECT 
    a.user_id,
    ir_ready,
    c.ebu_base_type,
    d.state,
    CASE WHEN intent.user_id IS NOT NULL THEN 1 ELSE 0 END AS intent_flag
FROM analytics_team.user_wise_onboarding a
LEFT JOIN ebu_base c
    ON a.user_id = c.user_id
LEFT JOIN analytics_team.user_dob_gender_details d
    ON a.user_id = d.user_id
LEFT JOIN (
    SELECT user_id 
    FROM mf_paytmmoney.user_onboarding_workflow_mapping 
    WHERE intent = 1
) AS intent 
    ON a.user_id = intent.user_id
WHERE ir_ready IS NOT NULL
  AND (
      '{{cohort}}' = 'ALL' 
      OR CHARINDEX(c.ebu_base_type, '{{cohort}}') > 0
  )
  AND a.user_id NOT IN (
      SELECT DISTINCT client_id
      FROM eq_summary.order_summary
      WHERE traded_qty > 0
  )

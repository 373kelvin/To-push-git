-- Redash query export
-- id: 23359
-- name: PDB BASE vs LK base
-- created_at: 2026-06-23T21:46:52.054Z
-- updated_at: 2026-06-23T21:51:28.554Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH pdp_funnel AS (
    SELECT COUNT(DISTINCT user_id) AS total_users
         , COUNT(DISTINCT CASE WHEN signup_date IS NOT NULL THEN user_id END) AS signup_date_cnt
         , COUNT(DISTINCT CASE WHEN app_install_date IS NOT NULL THEN user_id END) AS app_install_date_cnt
         , COUNT(DISTINCT CASE WHEN optin_dt IS NOT NULL THEN user_id END) AS optin_dt_cnt
         , COUNT(DISTINCT CASE WHEN plan_selected_dt IS NOT NULL THEN user_id END) AS plan_selected_dt_cnt
         , COUNT(DISTINCT CASE WHEN bank_add_request_dt IS NOT NULL THEN user_id END) AS bank_add_request_dt_cnt
         , COUNT(DISTINCT CASE WHEN tnc_accepted_dt IS NOT NULL THEN user_id END) AS tnc_accepted_dt_cnt
         , COUNT(DISTINCT CASE WHEN segment_select_dt IS NOT NULL THEN user_id END) AS segment_select_dt_cnt
         , COUNT(DISTINCT CASE WHEN fo_segment_select_dt IS NOT NULL THEN user_id END) AS fo_segment_select_dt_cnt
         , COUNT(DISTINCT CASE WHEN mtf_segment_select_dt IS NOT NULL THEN user_id END) AS mtf_segment_select_dt_cnt
         , COUNT(DISTINCT CASE WHEN add_per_details_dt IS NOT NULL THEN user_id END) AS add_per_details_dt_cnt
         , COUNT(DISTINCT CASE WHEN pan_created_date IS NOT NULL THEN user_id END) AS pan_created_date_cnt
         , COUNT(DISTINCT CASE WHEN pan_uploads_dt IS NOT NULL THEN user_id END) AS pan_uploads_dt_cnt
         , COUNT(DISTINCT CASE WHEN photo_submitted_dt IS NOT NULL THEN user_id END) AS photo_submitted_dt_cnt
         , COUNT(DISTINCT CASE WHEN sign_submitted_dt IS NOT NULL THEN user_id END) AS sign_submitted_dt_cnt
         , COUNT(DISTINCT CASE WHEN aadhar_validation_date IS NOT NULL THEN user_id END) AS aadhar_validation_date_cnt
         , COUNT(DISTINCT CASE WHEN email_verified_dt IS NOT NULL THEN user_id END) AS email_verified_dt_cnt
         , COUNT(DISTINCT CASE WHEN mobile_verified_dt IS NOT NULL THEN user_id END) AS mobile_verified_dt_cnt
         , COUNT(DISTINCT CASE WHEN nominee_submitted_date IS NOT NULL THEN user_id END) AS nominee_submitted_date_cnt
         , COUNT(DISTINCT CASE WHEN aof_verified_dt IS NOT NULL THEN user_id END) AS aof_verified_dt_cnt
         , COUNT(DISTINCT CASE WHEN esign_dt IS NOT NULL THEN user_id END) AS esign_dt_cnt
         , COUNT(DISTINCT CASE WHEN all_docs_submit_date IS NOT NULL THEN user_id END) AS all_docs_submit_date_cnt
         , COUNT(DISTINCT CASE WHEN all_docs_verified_date IS NOT NULL THEN user_id END) AS all_docs_verified_date_cnt
         , COUNT(DISTINCT CASE WHEN fno_proof_submit_dt IS NOT NULL THEN user_id END) AS fno_proof_submit_dt_cnt
         , COUNT(DISTINCT CASE WHEN readiness_date IS NOT NULL THEN user_id END) AS readiness_date_cnt
         , COUNT(DISTINCT CASE WHEN fo_readiness_date IS NOT NULL THEN user_id END) AS fo_readiness_date_cnt
         , COUNT(DISTINCT CASE WHEN mtf_readiness_date IS NOT NULL THEN user_id END) AS mtf_readiness_date_cnt
         , COUNT(DISTINCT CASE WHEN funds_add_date IS NOT NULL THEN user_id END) AS funds_add_date_cnt
         , COUNT(DISTINCT CASE WHEN first_trade_date IS NOT NULL THEN user_id END) AS first_trade_date_cnt
         , COUNT(DISTINCT CASE WHEN eq_first_trade_date IS NOT NULL THEN user_id END) AS eq_first_trade_date_cnt
         , COUNT(DISTINCT CASE WHEN fo_first_trade_date IS NOT NULL THEN user_id END) AS fo_first_trade_date_cnt
         , COUNT(DISTINCT CASE WHEN mtf_first_trade_date IS NOT NULL THEN user_id END) AS mtf_first_trade_date_cnt
         , COUNT(DISTINCT CASE WHEN first_mf_transacted IS NOT NULL THEN user_id END) AS first_mf_transacted_cnt
         , COUNT(DISTINCT CASE WHEN first_sip_date IS NOT NULL THEN user_id END) AS first_sip_date_cnt
         , COUNT(DISTINCT CASE WHEN first_lumpsum_date IS NOT NULL THEN user_id END) AS first_lumpsum_date_cnt
         , COUNT(DISTINCT CASE WHEN any_product_first_trade IS NOT NULL THEN user_id END) AS any_product_first_trade_cnt
         , COUNT(DISTINCT CASE WHEN etf_sip_first_dt IS NOT NULL THEN user_id END) AS etf_sip_first_dt_cnt
    FROM analytics_team.pdp_alt_base_journey
    WHERE signup_date >= DATE '2026-05-20'
),

lk1_funnel AS (
    SELECT COUNT(DISTINCT user_id) AS total_users
         , COUNT(DISTINCT CASE WHEN signup_date IS NOT NULL THEN user_id END) AS signup_date_cnt
         , COUNT(DISTINCT CASE WHEN app_install_date IS NOT NULL THEN user_id END) AS app_install_date_cnt
         , COUNT(DISTINCT CASE WHEN optin_dt IS NOT NULL THEN user_id END) AS optin_dt_cnt
         , COUNT(DISTINCT CASE WHEN plan_selected_dt IS NOT NULL THEN user_id END) AS plan_selected_dt_cnt
         , COUNT(DISTINCT CASE WHEN bank_add_request_dt IS NOT NULL THEN user_id END) AS bank_add_request_dt_cnt
         , COUNT(DISTINCT CASE WHEN tnc_accepted_dt IS NOT NULL THEN user_id END) AS tnc_accepted_dt_cnt
         , COUNT(DISTINCT CASE WHEN segment_select_dt IS NOT NULL THEN user_id END) AS segment_select_dt_cnt
         , COUNT(DISTINCT CASE WHEN fo_segment_select_dt IS NOT NULL THEN user_id END) AS fo_segment_select_dt_cnt
         , COUNT(DISTINCT CASE WHEN mtf_segment_select_dt IS NOT NULL THEN user_id END) AS mtf_segment_select_dt_cnt
         , COUNT(DISTINCT CASE WHEN add_per_details_dt IS NOT NULL THEN user_id END) AS add_per_details_dt_cnt
         , COUNT(DISTINCT CASE WHEN pan_created_date IS NOT NULL THEN user_id END) AS pan_created_date_cnt
         , COUNT(DISTINCT CASE WHEN pan_uploads_dt IS NOT NULL THEN user_id END) AS pan_uploads_dt_cnt
         , COUNT(DISTINCT CASE WHEN photo_submitted_dt IS NOT NULL THEN user_id END) AS photo_submitted_dt_cnt
         , COUNT(DISTINCT CASE WHEN sign_submitted_dt IS NOT NULL THEN user_id END) AS sign_submitted_dt_cnt
         , COUNT(DISTINCT CASE WHEN aadhar_validation_date IS NOT NULL THEN user_id END) AS aadhar_validation_date_cnt
         , COUNT(DISTINCT CASE WHEN email_verified_dt IS NOT NULL THEN user_id END) AS email_verified_dt_cnt
         , COUNT(DISTINCT CASE WHEN mobile_verified_dt IS NOT NULL THEN user_id END) AS mobile_verified_dt_cnt
         , COUNT(DISTINCT CASE WHEN nominee_submitted_date IS NOT NULL THEN user_id END) AS nominee_submitted_date_cnt
         , COUNT(DISTINCT CASE WHEN aof_verified_dt IS NOT NULL THEN user_id END) AS aof_verified_dt_cnt
         , COUNT(DISTINCT CASE WHEN esign_dt IS NOT NULL THEN user_id END) AS esign_dt_cnt
         , COUNT(DISTINCT CASE WHEN all_docs_submit_date IS NOT NULL THEN user_id END) AS all_docs_submit_date_cnt
         , COUNT(DISTINCT CASE WHEN all_docs_verified_date IS NOT NULL THEN user_id END) AS all_docs_verified_date_cnt
         , COUNT(DISTINCT CASE WHEN fno_proof_submit_dt IS NOT NULL THEN user_id END) AS fno_proof_submit_dt_cnt
         , COUNT(DISTINCT CASE WHEN readiness_date IS NOT NULL THEN user_id END) AS readiness_date_cnt
         , COUNT(DISTINCT CASE WHEN fo_readiness_date IS NOT NULL THEN user_id END) AS fo_readiness_date_cnt
         , COUNT(DISTINCT CASE WHEN mtf_readiness_date IS NOT NULL THEN user_id END) AS mtf_readiness_date_cnt
         , COUNT(DISTINCT CASE WHEN funds_add_date IS NOT NULL THEN user_id END) AS funds_add_date_cnt
         , COUNT(DISTINCT CASE WHEN first_trade_date IS NOT NULL THEN user_id END) AS first_trade_date_cnt
         , COUNT(DISTINCT CASE WHEN eq_first_trade_date IS NOT NULL THEN user_id END) AS eq_first_trade_date_cnt
         , COUNT(DISTINCT CASE WHEN fo_first_trade_date IS NOT NULL THEN user_id END) AS fo_first_trade_date_cnt
         , COUNT(DISTINCT CASE WHEN mtf_first_trade_date IS NOT NULL THEN user_id END) AS mtf_first_trade_date_cnt
         , COUNT(DISTINCT CASE WHEN first_mf_transacted IS NOT NULL THEN user_id END) AS first_mf_transacted_cnt
         , COUNT(DISTINCT CASE WHEN first_sip_date IS NOT NULL THEN user_id END) AS first_sip_date_cnt
         , COUNT(DISTINCT CASE WHEN first_lumpsum_date IS NOT NULL THEN user_id END) AS first_lumpsum_date_cnt
         , COUNT(DISTINCT CASE WHEN any_product_first_trade IS NOT NULL THEN user_id END) AS any_product_first_trade_cnt
         , COUNT(DISTINCT CASE WHEN etf_sip_first_dt IS NOT NULL THEN user_id END) AS etf_sip_first_dt_cnt
    FROM analytics_team.ob_data_prep_temp_with_workflow_lk1
    WHERE signup_date >= DATE '2026-05-20'
),

pdp_vertical AS (
    SELECT 'PDP' AS base, step_order, step AS dimension, user_count
    FROM (
        SELECT  1 AS step_order, 'total_users'              AS step, total_users              AS user_count FROM pdp_funnel
        UNION ALL SELECT  2, 'signup_date',              signup_date_cnt              FROM pdp_funnel
        UNION ALL SELECT  3, 'app_install_date',         app_install_date_cnt         FROM pdp_funnel
        UNION ALL SELECT  4, 'optin_dt',                 optin_dt_cnt                 FROM pdp_funnel
        UNION ALL SELECT  5, 'plan_selected_dt',         plan_selected_dt_cnt         FROM pdp_funnel
        UNION ALL SELECT  6, 'bank_add_request_dt',      bank_add_request_dt_cnt      FROM pdp_funnel
        UNION ALL SELECT  7, 'tnc_accepted_dt',          tnc_accepted_dt_cnt          FROM pdp_funnel
        UNION ALL SELECT  8, 'segment_select_dt',        segment_select_dt_cnt        FROM pdp_funnel
        UNION ALL SELECT  9, 'fo_segment_select_dt',     fo_segment_select_dt_cnt     FROM pdp_funnel
        UNION ALL SELECT 10, 'mtf_segment_select_dt',    mtf_segment_select_dt_cnt    FROM pdp_funnel
        UNION ALL SELECT 11, 'add_per_details_dt',       add_per_details_dt_cnt       FROM pdp_funnel
        UNION ALL SELECT 12, 'pan_created_date',         pan_created_date_cnt         FROM pdp_funnel
        UNION ALL SELECT 13, 'pan_uploads_dt',           pan_uploads_dt_cnt           FROM pdp_funnel
        UNION ALL SELECT 14, 'photo_submitted_dt',       photo_submitted_dt_cnt       FROM pdp_funnel
        UNION ALL SELECT 15, 'sign_submitted_dt',        sign_submitted_dt_cnt        FROM pdp_funnel
        UNION ALL SELECT 16, 'aadhar_validation_date',   aadhar_validation_date_cnt   FROM pdp_funnel
        UNION ALL SELECT 17, 'email_verified_dt',        email_verified_dt_cnt        FROM pdp_funnel
        UNION ALL SELECT 18, 'mobile_verified_dt',       mobile_verified_dt_cnt       FROM pdp_funnel
        UNION ALL SELECT 19, 'nominee_submitted_date',   nominee_submitted_date_cnt   FROM pdp_funnel
        UNION ALL SELECT 20, 'aof_verified_dt',          aof_verified_dt_cnt          FROM pdp_funnel
        UNION ALL SELECT 21, 'esign_dt',                 esign_dt_cnt                 FROM pdp_funnel
        UNION ALL SELECT 22, 'all_docs_submit_date',     all_docs_submit_date_cnt     FROM pdp_funnel
        UNION ALL SELECT 23, 'all_docs_verified_date',   all_docs_verified_date_cnt   FROM pdp_funnel
        UNION ALL SELECT 24, 'fno_proof_submit_dt',      fno_proof_submit_dt_cnt      FROM pdp_funnel
        UNION ALL SELECT 25, 'readiness_date',           readiness_date_cnt           FROM pdp_funnel
        UNION ALL SELECT 26, 'fo_readiness_date',        fo_readiness_date_cnt        FROM pdp_funnel
        UNION ALL SELECT 27, 'mtf_readiness_date',       mtf_readiness_date_cnt       FROM pdp_funnel
        UNION ALL SELECT 28, 'funds_add_date',           funds_add_date_cnt           FROM pdp_funnel
        UNION ALL SELECT 29, 'first_trade_date',         first_trade_date_cnt         FROM pdp_funnel
        UNION ALL SELECT 30, 'eq_first_trade_date',      eq_first_trade_date_cnt      FROM pdp_funnel
        UNION ALL SELECT 31, 'fo_first_trade_date',      fo_first_trade_date_cnt      FROM pdp_funnel
        UNION ALL SELECT 32, 'mtf_first_trade_date',     mtf_first_trade_date_cnt     FROM pdp_funnel
        UNION ALL SELECT 33, 'first_mf_transacted',      first_mf_transacted_cnt      FROM pdp_funnel
        UNION ALL SELECT 34, 'first_sip_date',           first_sip_date_cnt           FROM pdp_funnel
        UNION ALL SELECT 35, 'first_lumpsum_date',       first_lumpsum_date_cnt       FROM pdp_funnel
        UNION ALL SELECT 36, 'any_product_first_trade',  any_product_first_trade_cnt  FROM pdp_funnel
        UNION ALL SELECT 37, 'etf_sip_first_dt',         etf_sip_first_dt_cnt         FROM pdp_funnel
    ) t
),

lk1_vertical AS (
    SELECT 'LK1' AS base, step_order, step AS dimension, user_count
    FROM (
        SELECT  1 AS step_order, 'total_users'              AS step, total_users              AS user_count FROM lk1_funnel
        UNION ALL SELECT  2, 'signup_date',              signup_date_cnt              FROM lk1_funnel
        UNION ALL SELECT  3, 'app_install_date',         app_install_date_cnt         FROM lk1_funnel
        UNION ALL SELECT  4, 'optin_dt',                 optin_dt_cnt                 FROM lk1_funnel
        UNION ALL SELECT  5, 'plan_selected_dt',         plan_selected_dt_cnt         FROM lk1_funnel
        UNION ALL SELECT  6, 'bank_add_request_dt',      bank_add_request_dt_cnt      FROM lk1_funnel
        UNION ALL SELECT  7, 'tnc_accepted_dt',          tnc_accepted_dt_cnt          FROM lk1_funnel
        UNION ALL SELECT  8, 'segment_select_dt',        segment_select_dt_cnt        FROM lk1_funnel
        UNION ALL SELECT  9, 'fo_segment_select_dt',     fo_segment_select_dt_cnt     FROM lk1_funnel
        UNION ALL SELECT 10, 'mtf_segment_select_dt',    mtf_segment_select_dt_cnt    FROM lk1_funnel
        UNION ALL SELECT 11, 'add_per_details_dt',       add_per_details_dt_cnt       FROM lk1_funnel
        UNION ALL SELECT 12, 'pan_created_date',         pan_created_date_cnt         FROM lk1_funnel
        UNION ALL SELECT 13, 'pan_uploads_dt',           pan_uploads_dt_cnt           FROM lk1_funnel
        UNION ALL SELECT 14, 'photo_submitted_dt',       photo_submitted_dt_cnt       FROM lk1_funnel
        UNION ALL SELECT 15, 'sign_submitted_dt',        sign_submitted_dt_cnt        FROM lk1_funnel
        UNION ALL SELECT 16, 'aadhar_validation_date',   aadhar_validation_date_cnt   FROM lk1_funnel
        UNION ALL SELECT 17, 'email_verified_dt',        email_verified_dt_cnt        FROM lk1_funnel
        UNION ALL SELECT 18, 'mobile_verified_dt',       mobile_verified_dt_cnt       FROM lk1_funnel
        UNION ALL SELECT 19, 'nominee_submitted_date',   nominee_submitted_date_cnt   FROM lk1_funnel
        UNION ALL SELECT 20, 'aof_verified_dt',          aof_verified_dt_cnt          FROM lk1_funnel
        UNION ALL SELECT 21, 'esign_dt',                 esign_dt_cnt                 FROM lk1_funnel
        UNION ALL SELECT 22, 'all_docs_submit_date',     all_docs_submit_date_cnt     FROM lk1_funnel
        UNION ALL SELECT 23, 'all_docs_verified_date',   all_docs_verified_date_cnt   FROM lk1_funnel
        UNION ALL SELECT 24, 'fno_proof_submit_dt',      fno_proof_submit_dt_cnt      FROM lk1_funnel
        UNION ALL SELECT 25, 'readiness_date',           readiness_date_cnt           FROM lk1_funnel
        UNION ALL SELECT 26, 'fo_readiness_date',        fo_readiness_date_cnt        FROM lk1_funnel
        UNION ALL SELECT 27, 'mtf_readiness_date',       mtf_readiness_date_cnt       FROM lk1_funnel
        UNION ALL SELECT 28, 'funds_add_date',           funds_add_date_cnt           FROM lk1_funnel
        UNION ALL SELECT 29, 'first_trade_date',         first_trade_date_cnt         FROM lk1_funnel
        UNION ALL SELECT 30, 'eq_first_trade_date',      eq_first_trade_date_cnt      FROM lk1_funnel
        UNION ALL SELECT 31, 'fo_first_trade_date',      fo_first_trade_date_cnt      FROM lk1_funnel
        UNION ALL SELECT 32, 'mtf_first_trade_date',     mtf_first_trade_date_cnt     FROM lk1_funnel
        UNION ALL SELECT 33, 'first_mf_transacted',      first_mf_transacted_cnt      FROM lk1_funnel
        UNION ALL SELECT 34, 'first_sip_date',           first_sip_date_cnt           FROM lk1_funnel
        UNION ALL SELECT 35, 'first_lumpsum_date',       first_lumpsum_date_cnt       FROM lk1_funnel
        UNION ALL SELECT 36, 'any_product_first_trade',  any_product_first_trade_cnt  FROM lk1_funnel
        UNION ALL SELECT 37, 'etf_sip_first_dt',         etf_sip_first_dt_cnt         FROM lk1_funnel
    ) t
),

combined AS (
    SELECT * FROM pdp_vertical
    UNION ALL
    SELECT * FROM lk1_vertical
),

base_totals AS (
    SELECT MAX(CASE WHEN base = 'PDP' AND step_order = 1 THEN user_count END) AS pdp_total_users
         , MAX(CASE WHEN base = 'LK1' AND step_order = 1 THEN user_count END) AS lk1_total_users
    FROM combined
)

-- Side-by-side: PDP cols together, LK1 cols together
-- pct = row user_count / that base total_users * 100
SELECT c.step_order
     , c.dimension
     , MAX(CASE WHEN c.base = 'PDP' THEN c.user_count END) AS pdp_user_count
     , ROUND(
           100.0 * MAX(CASE WHEN c.base = 'PDP' THEN c.user_count END)
           / NULLIF(bt.pdp_total_users, 0)
         , 2) AS pdp_pct
     , MAX(CASE WHEN c.base = 'LK1' THEN c.user_count END) AS lk1_user_count
     , ROUND(
           100.0 * MAX(CASE WHEN c.base = 'LK1' THEN c.user_count END)
           / NULLIF(bt.lk1_total_users, 0)
         , 2) AS lk1_pct
FROM combined c
CROSS JOIN base_totals bt
GROUP BY c.step_order, c.dimension, bt.pdp_total_users, bt.lk1_total_users
ORDER BY c.step_order;

-- Alternative: long format (uncomment to use instead of query above)
-- SELECT base, step_order, dimension, user_count
-- FROM combined
-- ORDER BY step_order, base;

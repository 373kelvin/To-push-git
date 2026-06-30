-- Redash query export
-- id: 22540
-- name: DAU METRICS 2
-- created_at: 2026-05-18T07:45:58.224Z
-- updated_at: 2026-05-25T06:56:46.452Z
-- tags: (none)
-- categories: onboarding, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- Total DAU
SELECT 'total dau' AS segment, COUNT(DISTINCT user_id) AS user_count
FROM pf_analytics.user_activity_track
WHERE created_at::date = current_date::date


union all


-- Segment 1: Signup, no esign (DAU)
SELECT 'signup but no esign' AS segment, COUNT(DISTINCT a.user_id) AS user_count
FROM mf_paytmmoney.user_profiles a
LEFT JOIN (
    SELECT DISTINCT user_id
    FROM mf_paytmmoney.user_onboarding_journey
    WHERE onboarding_step = 'E_SIGN'
    AND sub_product = 'CASH'
    AND status = 'VERIFIED'
    AND created_at::date = current_date::date
) b ON a.user_id = b.user_id
INNER JOIN pf_analytics.user_activity_track dau ON a.user_id = dau.user_id
    AND dau.created_at::date = current_date::date
--WHERE a.created_at::date = current_date::date
AND b.user_id IS NULL

UNION ALL

-- Segment 2: IR users, not traded today (DAU)
SELECT 'ir but not traded today ' AS segment, COUNT(DISTINCT a.user_id::varchar) AS user_count
FROM mf_paytmmoney.ir_users a
LEFT JOIN (
    SELECT DISTINCT client_id::varchar AS client_id
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
    AND good_till_days_date::date = current_date::date
    UNION
    SELECT DISTINCT eq_client_id::varchar AS client_id
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0 AND eq_cf_flag != '-1'
    AND eq_msg_code = '2222' AND eq_good_till_date::date = current_date::date
    UNION
    SELECT DISTINCT drv_client_id::varchar AS client_id
    FROM eq_mo_oms.drv_orders
    WHERE drv_total_traded_qty > 0 AND drv_cf_flag != '-1'
    AND drv_msg_code = '2222' AND drv_good_till_date::date = current_date::date
    UNION
    SELECT DISTINCT pm_user_id::varchar AS client_id
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_type = 'PURCHASE'
    AND pm_payment_status = 'PAYMENTDONE'
    AND transaction_date IS NOT NULL
    AND transaction_date::date = current_date::date
) eq_traded ON a.user_id::varchar = eq_traded.client_id
INNER JOIN pf_analytics.user_activity_track dau ON a.user_id::varchar = dau.user_id::varchar
    AND dau.created_at::date = current_date::date
--WHERE a.created_at::date = current_date::date
AND eq_traded.client_id IS NULL

UNION ALL

-- Segment 3: Ever traded, not MTU this month (DAU)
SELECT 'ever traded not mtu' AS segment, COUNT(DISTINCT a.user_id::varchar) AS user_count
FROM analytics_team.ever_traded_users_behavoiour4 a
LEFT JOIN (
    SELECT DISTINCT client_id::varchar AS client_id
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
    AND good_till_days_date::date >= to_char(current_date, 'yyyy-mm-01')::date
    UNION
    SELECT DISTINCT eq_client_id::varchar AS client_id
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0 AND eq_cf_flag != '-1'
    AND eq_msg_code = '2222'
    AND eq_good_till_date::date >= to_char(current_date, 'yyyy-mm-01')::date
    UNION
    SELECT DISTINCT drv_client_id::varchar AS client_id
    FROM eq_mo_oms.drv_orders
    WHERE drv_total_traded_qty > 0 AND drv_cf_flag != '-1'
    AND drv_msg_code = '2222'
    AND drv_good_till_date::date >= to_char(current_date, 'yyyy-mm-01')::date
    UNION
    SELECT DISTINCT pm_user_id::varchar AS client_id
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_type = 'PURCHASE'
    AND pm_payment_status = 'PAYMENTDONE'
    AND transaction_date IS NOT NULL
    AND transaction_date::date >= to_char(current_date, 'yyyy-mm-01')::date
) mtu_month ON a.user_id::varchar = mtu_month.client_id
INNER JOIN pf_analytics.user_activity_track dau ON a.user_id::varchar = dau.user_id::varchar
    AND dau.created_at::date = current_date::date
WHERE mtu_month.client_id IS NULL

UNION ALL

-- Segment 4: Not traded this month, AUM > 1000 (DAU)
SELECT 'not mtu aum > 1k' AS segment, COUNT(DISTINCT a.user_id::varchar) AS user_count
FROM analytics_team.ever_traded_users_behavoiour4 a
LEFT JOIN (
    SELECT DISTINCT client_id::varchar AS client_id
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
    AND good_till_days_date::date >= to_char(current_date, 'yyyy-mm-01')::date
    UNION
    SELECT DISTINCT eq_client_id::varchar AS client_id
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0 AND eq_cf_flag != '-1'
    AND eq_msg_code = '2222'
    AND eq_good_till_date::date >= to_char(current_date, 'yyyy-mm-01')::date
    UNION
    SELECT DISTINCT drv_client_id::varchar AS client_id
    FROM eq_mo_oms.drv_orders
    WHERE drv_total_traded_qty > 0 AND drv_cf_flag != '-1'
    AND drv_msg_code = '2222'
    AND drv_good_till_date::date >= to_char(current_date, 'yyyy-mm-01')::date
    UNION
    SELECT DISTINCT pm_user_id::varchar AS client_id
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_type = 'PURCHASE'
    AND pm_payment_status = 'PAYMENTDONE'
    AND transaction_date IS NOT NULL
    AND transaction_date::date >= to_char(current_date, 'yyyy-mm-01')::date
) mtu_month ON a.user_id::varchar = mtu_month.client_id
INNER JOIN pf_analytics.user_activity_track dau ON a.user_id::varchar = dau.user_id::varchar
    AND dau.created_at::date = current_date::date
WHERE mtu_month.client_id IS NULL
AND (COALESCE(a.eq_aum, 0) + COALESCE(a.mf_aum, 0) + COALESCE(a.nps_aum, 0)) > 1000

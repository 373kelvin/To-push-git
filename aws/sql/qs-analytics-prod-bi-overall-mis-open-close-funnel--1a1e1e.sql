-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-overall_mis_open_close_funnel
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-overall_mis_open_close_funnel
-- fetched_at: 2026-06-30 04:22:54
--
DROP TABLE IF EXISTS analytics_team.overall_mis_open_close_funnel;
CREATE TABLE analytics_team.overall_mis_open_close_funnel AS
WITH date_windows AS (
    SELECT 
        date_trunc('month', current_date) AS this_month,
        date_trunc('month', current_date - interval '1 month') AS last_month_start,
        date_trunc('month', current_date - interval '2 month') AS last_to_last_month_start,
        date_trunc('quarter', current_date) AS this_quarter,
        date_trunc('quarter', current_date - interval '3 month') AS last_quarter_start,
        date_trunc('quarter', current_date - interval '6 month') AS prev_quarter_start
),
signups AS (
    SELECT  
        a.user_id,
        b.channel,
        DATE(a.created_at) AS dt
    FROM mf_paytmmoney.user_profiles a
    LEFT JOIN analytics_team.user_level_channel_new_attribution b
        ON a.user_id = b.user_id
    WHERE a.created_at >= current_date - interval '1 year'
),
irs AS (
    SELECT 
        a.user_id,
        b.channel,
        a.readiness_date::date AS dt
    FROM mf_paytmmoney.ir_users a
    LEFT JOIN analytics_team.user_level_channel_new_attribution b
        ON a.user_id = b.user_id
    WHERE a.financial_product = 'EQUITY'
      AND a.sub_product = 'CASH'
      AND a.readiness_date >= current_date - interval '1 year'
),
funds AS (
    SELECT 
        a.customer_id AS user_id,
        b.channel,
        MIN(a.created_at)::date AS dt
    FROM eq_fms.fms_txn a
    LEFT JOIN analytics_team.user_level_channel_new_attribution b
        ON a.customer_id = b.user_id
    WHERE a.fms_txn_type = 'C'
      AND a.payment_status = 'S'
    GROUP BY a.customer_id, b.channel
),
traded AS (
    SELECT
        a.client_id AS user_id,
        b.channel,
        MIN(good_till_days_date) AS overall_trade_date,
        MIN(CASE WHEN segment = 'E' THEN good_till_days_date END) AS eq_trade_date,
        MIN(CASE WHEN segment = 'D' THEN good_till_days_date END) AS fo_trade_date,
        MIN(CASE WHEN segment = 'E' AND product = 'F' THEN good_till_days_date END) AS mtf_trade_date
    FROM eq_summary.order_summary a
    LEFT JOIN analytics_team.user_level_channel_new_attribution b
        ON a.client_id = b.user_id
    WHERE a.traded_qty > 0
    and good_till_days_date >= current_date - interval '1 year'
    GROUP BY a.client_id, b.channel
),
mf AS (
    SELECT 
        a.pm_user_id AS user_id,
        b.channel,
        MIN(DATE(a.transaction_date)) AS dt
    FROM mf_transaction.mf_transaction a
    LEFT JOIN analytics_team.user_level_channel_new_attribution b
        ON a.pm_user_id = b.user_id
    WHERE a.pm_transaction_type = 'PURCHASE'
      AND a.pm_payment_status = 'PAYMENTDONE'
      AND a.transaction_date >= current_date - interval '1 year'
    GROUP BY a.pm_user_id, b.channel
),

app_install as (SELECT
    a.user_id,
    b.channel,
    MIN(created_at) AS dt
  FROM mf_communication.communication_user_device_mapping a
    LEFT JOIN analytics_team.user_level_channel_new_attribution b
        ON a.user_id = b.user_id
    where a.created_at >= current_date - interval '1 year'
  GROUP BY a.user_id,2), 


close AS (
    SELECT 
        s.user_id,
        s.channel,
        s.dt AS signup_date,
        i.dt AS ir_ready_date,
        f.dt AS fund_date,
        t.overall_trade_date,
        t.eq_trade_date,
        t.fo_trade_date,
        t.mtf_trade_date,
        m.dt AS mf_dt,
        ai.dt AS ai_dt
    FROM signups s
    LEFT JOIN irs i ON s.user_id = i.user_id
    LEFT JOIN funds f ON s.user_id = f.user_id
    LEFT JOIN traded t ON s.user_id = t.user_id
    LEFT JOIN mf m ON s.user_id = m.user_id
    LEFT JOIN app_install ai ON s.user_id = ai.user_id
)

-- =======================
-- OPEN FUNNEL
-- =======================
SELECT 'a.signups' AS user_tag, 'open' AS funnel, channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', dt) = (SELECT this_month FROM date_windows) THEN user_id END) AS current_month,
       COUNT(DISTINCT CASE WHEN dt >= (SELECT last_month_start FROM date_windows) AND dt < (SELECT this_month FROM date_windows) THEN user_id END) AS last_month,
       COUNT(DISTINCT CASE WHEN dt >= (SELECT last_to_last_month_start FROM date_windows) AND dt < (SELECT last_month_start FROM date_windows) THEN user_id END) AS last_to_last_month,
       
       COUNT(DISTINCT CASE WHEN dt >= (SELECT last_quarter_start FROM date_windows) AND dt < (SELECT this_quarter FROM date_windows) THEN user_id END) AS last_quarter,
       COUNT(DISTINCT CASE WHEN dt >= (SELECT prev_quarter_start FROM date_windows) AND dt < (SELECT last_quarter_start FROM date_windows) THEN user_id END) AS last_to_last_quarter
FROM signups
GROUP BY 1,2,3

UNION ALL
SELECT 'b.irs', 'open', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', dt) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN dt >= (SELECT last_month_start FROM date_windows) AND dt < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN dt >= (SELECT last_to_last_month_start FROM date_windows) AND dt < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN dt >= (SELECT last_quarter_start FROM date_windows) AND dt < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN dt >= (SELECT prev_quarter_start FROM date_windows) AND dt < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM irs
GROUP BY 1,2,3

UNION ALL
SELECT 'c.funds', 'open', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', dt) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN dt >= (SELECT last_month_start FROM date_windows) AND dt < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN dt >= (SELECT last_to_last_month_start FROM date_windows) AND dt < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN dt >= (SELECT last_quarter_start FROM date_windows) AND dt < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN dt >= (SELECT prev_quarter_start FROM date_windows) AND dt < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM funds
GROUP BY 1,2,3

UNION ALL
SELECT 'd.overall_trades', 'open', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', overall_trade_date) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN overall_trade_date >= (SELECT last_month_start FROM date_windows) AND overall_trade_date < (SELECT this_month FROM date_windows) THEN user_id END),
        COUNT(DISTINCT CASE WHEN overall_trade_date >= (SELECT last_to_last_month_start FROM date_windows) AND overall_trade_date < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN overall_trade_date >= (SELECT last_quarter_start FROM date_windows) AND overall_trade_date < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN overall_trade_date >= (SELECT prev_quarter_start FROM date_windows) AND overall_trade_date < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM traded
GROUP BY 1,2,3

UNION ALL
SELECT 'e.eq_trades', 'open', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', eq_trade_date) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN eq_trade_date >= (SELECT last_month_start FROM date_windows) AND eq_trade_date < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN eq_trade_date >= (SELECT last_to_last_month_start FROM date_windows) AND eq_trade_date < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN eq_trade_date >= (SELECT last_quarter_start FROM date_windows) AND eq_trade_date < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN eq_trade_date >= (SELECT prev_quarter_start FROM date_windows) AND eq_trade_date < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM traded
GROUP BY 1,2,3

UNION ALL
SELECT 'f.fo_trades', 'open', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', fo_trade_date) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN fo_trade_date >= (SELECT last_month_start FROM date_windows) AND fo_trade_date < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN fo_trade_date >= (SELECT last_to_last_month_start FROM date_windows) AND fo_trade_date < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN fo_trade_date >= (SELECT last_quarter_start FROM date_windows) AND fo_trade_date < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN fo_trade_date >= (SELECT prev_quarter_start FROM date_windows) AND fo_trade_date < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM traded
GROUP BY 1,2,3

UNION ALL
SELECT 'g.mtf_trades', 'open', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', mtf_trade_date) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN mtf_trade_date >= (SELECT last_month_start FROM date_windows) AND mtf_trade_date < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN mtf_trade_date >= (SELECT last_to_last_month_start FROM date_windows) AND mtf_trade_date < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN mtf_trade_date >= (SELECT last_quarter_start FROM date_windows) AND mtf_trade_date < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN mtf_trade_date >= (SELECT prev_quarter_start FROM date_windows) AND mtf_trade_date < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM traded
GROUP BY 1,2,3

UNION ALL
SELECT 'h.mf', 'open', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', dt) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN dt >= (SELECT last_month_start FROM date_windows) AND dt < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN dt >= (SELECT last_to_last_month_start FROM date_windows) AND dt < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN dt >= (SELECT last_quarter_start FROM date_windows) AND dt < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN dt >= (SELECT prev_quarter_start FROM date_windows) AND dt < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM mf
GROUP BY 1,2,3

UNION ALL
SELECT 'i.app_install', 'open', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', dt) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN dt >= (SELECT last_month_start FROM date_windows) AND dt < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN dt >= (SELECT last_to_last_month_start FROM date_windows) AND dt < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN dt >= (SELECT last_quarter_start FROM date_windows) AND dt < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN dt >= (SELECT prev_quarter_start FROM date_windows) AND dt < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM app_install
GROUP BY 1,2,3

-- =======================
-- CLOSE FUNNEL
-- =======================
UNION ALL
SELECT 'a.signups', 'close', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', signup_date) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN signup_date >= (SELECT last_month_start FROM date_windows) AND signup_date < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN signup_date >= (SELECT last_to_last_month_start FROM date_windows) AND signup_date < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN signup_date >= (SELECT last_quarter_start FROM date_windows) AND signup_date < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN signup_date >= (SELECT prev_quarter_start FROM date_windows) AND signup_date < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM close
GROUP BY 1,2,3

UNION ALL
SELECT 'b.irs', 'close', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', ir_ready_date) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN ir_ready_date >= (SELECT last_month_start FROM date_windows) AND ir_ready_date < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN ir_ready_date >= (SELECT last_to_last_month_start FROM date_windows) AND ir_ready_date < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN ir_ready_date >= (SELECT last_quarter_start FROM date_windows) AND ir_ready_date < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN ir_ready_date >= (SELECT prev_quarter_start FROM date_windows) AND ir_ready_date < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM close
GROUP BY 1,2,3

UNION ALL
SELECT 'c.funds', 'close', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', fund_date) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN fund_date >= (SELECT last_month_start FROM date_windows) AND fund_date < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN fund_date >= (SELECT last_to_last_month_start FROM date_windows) AND fund_date < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN fund_date >= (SELECT last_quarter_start FROM date_windows) AND fund_date < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN fund_date >= (SELECT prev_quarter_start FROM date_windows) AND fund_date < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM close
GROUP BY 1,2,3

UNION ALL
SELECT 'd.overall_trades', 'close', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', overall_trade_date) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN overall_trade_date >= (SELECT last_month_start FROM date_windows) AND overall_trade_date < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN overall_trade_date >= (SELECT last_to_last_month_start FROM date_windows) AND overall_trade_date < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN overall_trade_date >= (SELECT last_quarter_start FROM date_windows) AND overall_trade_date < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN overall_trade_date >= (SELECT prev_quarter_start FROM date_windows) AND overall_trade_date < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM close
GROUP BY 1,2,3

UNION ALL
SELECT 'e.eq_trades', 'close', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', eq_trade_date) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN eq_trade_date >= (SELECT last_month_start FROM date_windows) AND eq_trade_date < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN eq_trade_date >= (SELECT last_to_last_month_start FROM date_windows) AND eq_trade_date < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN eq_trade_date >= (SELECT last_quarter_start FROM date_windows) AND eq_trade_date < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN eq_trade_date >= (SELECT prev_quarter_start FROM date_windows) AND eq_trade_date < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM close
GROUP BY 1,2,3

UNION ALL
SELECT 'f.fo_trades', 'close', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', fo_trade_date) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN fo_trade_date >= (SELECT last_month_start FROM date_windows) AND fo_trade_date < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN fo_trade_date >= (SELECT last_to_last_month_start FROM date_windows) AND fo_trade_date < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN fo_trade_date >= (SELECT last_quarter_start FROM date_windows) AND fo_trade_date < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN fo_trade_date >= (SELECT prev_quarter_start FROM date_windows) AND fo_trade_date < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM close
GROUP BY 1,2,3

UNION ALL
SELECT 'g.mtf_trades', 'close', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', mtf_trade_date) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN mtf_trade_date >= (SELECT last_month_start FROM date_windows) AND mtf_trade_date < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN mtf_trade_date >= (SELECT last_to_last_month_start FROM date_windows) AND mtf_trade_date < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN mtf_trade_date >= (SELECT last_quarter_start FROM date_windows) AND mtf_trade_date < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN mtf_trade_date >= (SELECT prev_quarter_start FROM date_windows) AND mtf_trade_date < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM close
GROUP BY 1,2,3

UNION ALL
SELECT 'h.mf', 'close', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', mf_dt) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN mf_dt >= (SELECT last_month_start FROM date_windows) AND mf_dt < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN mf_dt >= (SELECT last_to_last_month_start FROM date_windows) AND mf_dt < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN mf_dt >= (SELECT last_quarter_start FROM date_windows) AND mf_dt < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN mf_dt >= (SELECT prev_quarter_start FROM date_windows) AND mf_dt < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM close
GROUP BY 1,2,3

UNION ALL
SELECT 'i.app_install', 'close', channel,
       COUNT(DISTINCT CASE WHEN date_trunc('month', ai_dt) = (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN ai_dt >= (SELECT last_month_start FROM date_windows) AND ai_dt < (SELECT this_month FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN ai_dt >= (SELECT last_to_last_month_start FROM date_windows) AND ai_dt < (SELECT last_month_start FROM date_windows) THEN user_id END),
       
       COUNT(DISTINCT CASE WHEN ai_dt >= (SELECT last_quarter_start FROM date_windows) AND ai_dt < (SELECT this_quarter FROM date_windows) THEN user_id END),
       COUNT(DISTINCT CASE WHEN ai_dt >= (SELECT prev_quarter_start FROM date_windows) AND ai_dt < (SELECT last_quarter_start FROM date_windows) THEN user_id END)
FROM close
GROUP BY 1,2,3

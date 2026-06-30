-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-ever_traded_users_behavoiour4_app_ver
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-ever_traded_users_behavoiour4_app_ver
-- fetched_at: 2026-06-30 05:06:14
--
--drop table analytics_team.ever_traded_users_behavoiour4_tnc cascade;


WITH order_summary AS (
    SELECT * FROM eq_summary.order_summary
),

ebu_base AS (
    SELECT DISTINCT client_id::VARCHAR AS user_id
    FROM order_summary
    WHERE traded_qty > 0
),

--- user wise onboarding table
user_onboarding_base AS (
    SELECT * FROM analytics_team.user_wise_onboarding
),

---- onboarding details
ucc AS (
    SELECT DISTINCT user_id::VARCHAR AS user_id, 
                    equity_ucc::VARCHAR AS equity_ucc
    FROM mf_paytmmoney.user_onboarding_details
),

--- user trade dates
user_trade_dates AS (
    SELECT DISTINCT user_id::VARCHAR AS user_id,
                    first_trade_date, last_trade_date,
                    eq_last_trade_date, fo_last_trade_date,
                    first_mf_transacted, last_mf_transacted
    FROM analytics_team.user_trade_dates
),

--- mf transaction table
mf_transaction AS (
    SELECT * FROM mf_transaction.mf_transaction
),

security_master AS (
    SELECT * FROM analytics_team.rms_client_security_limit_master
),

--- eq aum table
eq_aum AS (
    SELECT a.user_id::VARCHAR AS user_id,
           SUM(total_invested)        AS invested_amnt,
           COUNT(DISTINCT b.isin)     AS stocks,
           SUM(total_aum)             AS eq_aum
    FROM analytics_team.rms_client_security_limit_2 AS a
    LEFT JOIN security_master AS b
           ON a.user_id::VARCHAR = b.user_id::VARCHAR
    GROUP BY 1
),

--- mf aum table
mf_aum AS (
    SELECT a.user_id::VARCHAR AS user_id,
           SUM(a.total_allocated_units * b.nav) AS mf_aum,
           SUM(a.total_invested_amount)          AS total_invested_amount
    FROM (
        SELECT isin, CAST(user_id AS VARCHAR) AS user_id,
               total_allocated_units, total_invested_amount
        FROM mf_portfolio.portfolio_schemeview
        WHERE total_allocated_units > 0
    ) a
    LEFT JOIN (
        SELECT isin, nav FROM mf_portfolio.portfolio_latest_nav_info
    ) b ON a.isin = b.isin
    GROUP BY 1
),

--- daily orders table
orders AS (
    SELECT CAST(a.user_id AS VARCHAR) AS user_id,
           SUM(CASE WHEN eq_orders > 0 THEN eq_orders ELSE 0 END) AS eq_orders,

           -- EQ orders by cohort window
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '10 days' THEN a.eq_orders ELSE 0 END) AS eq_orders_10d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '30 days' THEN a.eq_orders ELSE 0 END) AS eq_orders_30d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '60 days' THEN a.eq_orders ELSE 0 END) AS eq_orders_60d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '90 days' THEN a.eq_orders ELSE 0 END) AS eq_orders_90d,
           SUM(CASE WHEN date(a.order_date) > date(b.first_trade_date) + INTERVAL '90 days'                                                                 THEN a.eq_orders ELSE 0 END) AS eq_orders_after_90d,

           -- FO orders by cohort window
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '10 days' THEN a.fo_orders ELSE 0 END) AS fo_orders_10d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '30 days' THEN a.fo_orders ELSE 0 END) AS fo_orders_30d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '60 days' THEN a.fo_orders ELSE 0 END) AS fo_orders_60d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '90 days' THEN a.fo_orders ELSE 0 END) AS fo_orders_90d,
           SUM(CASE WHEN date(a.order_date) > date(b.first_trade_date) + INTERVAL '90 days'                                                                 THEN a.fo_orders ELSE 0 END) AS fo_orders_after_90d,

           -- Intraday orders by cohort window
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '10 days' THEN a.int_orders ELSE 0 END) AS int_orders_10d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '30 days' THEN a.int_orders ELSE 0 END) AS int_orders_30d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '60 days' THEN a.int_orders ELSE 0 END) AS int_orders_60d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '90 days' THEN a.int_orders ELSE 0 END) AS int_orders_90d,
           SUM(CASE WHEN date(a.order_date) > date(b.first_trade_date) + INTERVAL '90 days'                                                                  THEN a.int_orders ELSE 0 END) AS int_orders_after_90d,

           -- Cash orders (eq - intraday) by cohort window
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '10 days' THEN a.eq_orders - a.int_orders ELSE 0 END) AS cash_orders_10d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '30 days' THEN a.eq_orders - a.int_orders ELSE 0 END) AS cash_orders_30d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '60 days' THEN a.eq_orders - a.int_orders ELSE 0 END) AS cash_orders_60d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '90 days' THEN a.eq_orders - a.int_orders ELSE 0 END) AS cash_orders_90d,
           SUM(CASE WHEN date(a.order_date) > date(b.first_trade_date) + INTERVAL '90 days'                                                                  THEN a.eq_orders - a.int_orders ELSE 0 END) AS cash_orders_after_90d,

           -- MTF orders by cohort window
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '10 days' THEN a.mtf_orders ELSE 0 END) AS mtf_orders_10d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '30 days' THEN a.mtf_orders ELSE 0 END) AS mtf_orders_30d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '60 days' THEN a.mtf_orders ELSE 0 END) AS mtf_orders_60d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '90 days' THEN a.mtf_orders ELSE 0 END) AS mtf_orders_90d,
           SUM(CASE WHEN date(a.order_date) > date(b.first_trade_date) + INTERVAL '90 days'                                                                  THEN a.mtf_orders ELSE 0 END) AS mtf_orders_after_90d,

           -- Month-level aggregates (LM / CM)
           SUM(CASE WHEN to_char(add_months(getdate(), -1), 'yyyy-mm') = to_char(date(order_date), 'yyyy-mm') THEN eq_orders  ELSE 0 END) AS LM_eq_orders,
           SUM(CASE WHEN to_char(add_months(getdate(),  0), 'yyyy-mm') = to_char(date(order_date), 'yyyy-mm') THEN eq_orders  ELSE 0 END) AS CM_eq_orders,
           SUM(CASE WHEN fo_orders > 0 THEN fo_orders END)                                                                                AS fo_orders,
           SUM(CASE WHEN to_char(add_months(getdate(), -1), 'yyyy-mm') = to_char(date(order_date), 'yyyy-mm') THEN fo_orders  ELSE 0 END) AS LM_fo_orders,
           SUM(CASE WHEN to_char(add_months(getdate(),  0), 'yyyy-mm') = to_char(date(order_date), 'yyyy-mm') THEN fo_orders  ELSE 0 END) AS CM_fo_orders,
           SUM(CASE WHEN to_char(add_months(getdate(), -1), 'yyyy-mm') = to_char(date(order_date), 'yyyy-mm') THEN mtf_orders ELSE 0 END) AS lm_mtf_orders,
           SUM(CASE WHEN to_char(add_months(getdate(),  0), 'yyyy-mm') = to_char(date(order_date), 'yyyy-mm') THEN mtf_orders ELSE 0 END) AS cm_mtf_orders

    FROM analytics_team.user_wise_orders_daily AS a
    JOIN user_onboarding_base AS b
      ON CAST(a.user_id AS VARCHAR) = CAST(b.user_id AS VARCHAR)
    WHERE total_orders > 0
    GROUP BY 1
),

--- active SIP
sip AS (
    SELECT DISTINCT CAST(user_id AS VARCHAR) AS user_id
    FROM mf_transaction.mf_user_sip
    WHERE date(sip_registered_date) >= '2018-09-04'
      AND status = 'ACTIVE'
),

--- final category bucket
final_category_bucket AS (
    SELECT DISTINCT CAST(user_id AS VARCHAR) AS user_id,
                    bucket AS pml_class
    FROM analytics_team.final_category_bucket
),

--- activity table
activity AS (
    SELECT DISTINCT CAST(user_id AS VARCHAR) AS user_id, date(created_at) AS visited_date
    FROM pf_analytics.user_activity_track
    UNION ALL
    SELECT DISTINCT CAST(user_id AS VARCHAR) AS user_id, date(created_at) AS visited_date
    FROM pf_analytics.user_activity_track_back_up
),

max_visit AS (
    SELECT CAST(user_id AS VARCHAR) AS user_id,
           MAX(visited_date)        AS last_visited_date
    FROM (
        SELECT user_id, visited_date FROM activity
        UNION ALL
        SELECT CAST(user_id AS VARCHAR) AS user_id, last_trade_date AS visited_date
        FROM user_trade_dates
    )
    GROUP BY 1
),

user_onboarding AS (
    SELECT DISTINCT CAST(user_id AS VARCHAR) AS user_id,
                    channel, source, status
    FROM user_onboarding_base
),

bond_holding AS (
    SELECT CAST(user_id AS VARCHAR)           AS user_id,
           SUM(holding_quantity * close_price) AS BOND_Holdings
    FROM security_master
    WHERE isin IN (SELECT isin FROM analytics_team.bonds_isin_ebu4)
    GROUP BY 1
),

--- IPO
ipo AS (
    SELECT DISTINCT CAST(customer_id AS VARCHAR) AS user_id,
                    MAX(created_at)               AS last_ipo_date
    FROM ipo_data.ipo_application
    WHERE application_status = 'PAYMENT_SUCCESS'
    GROUP BY 1
),

--- profit and loss


filtered_base AS (
    SELECT
        gld_cam_eq_bo_code,
        gld_isin_code,
        gld_buy_date,
        gld_gain_loss_amt,
        gld_prcss_date
    FROM dbo.gld_txn_gain_loss_dtls_eq_real
    WHERE gld_buy_date >= '2021-01-01'
),

latest_records AS (
    SELECT
        gld_cam_eq_bo_code,
        gld_isin_code,
        gld_buy_date,
        gld_gain_loss_amt
    FROM (
        SELECT *,
               ROW_NUMBER() OVER (
                   PARTITION BY gld_cam_eq_bo_code, gld_isin_code, gld_buy_date
                   ORDER BY gld_prcss_date DESC
               ) AS rn
        FROM filtered_base
    ) t
    WHERE rn = 1
),

final_agg AS (
    SELECT 
        u.user_id,
        l.gld_gain_loss_amt,
        l.gld_buy_date
    FROM latest_records l
    JOIN ucc u
        ON l.gld_cam_eq_bo_code = u.equity_ucc
),

pnl as (SELECT 
    user_id,
    SUM(gld_gain_loss_amt) AS Ov_PL,

    SUM(
        CASE 
            WHEN gld_buy_date >= date_trunc('month', current_date - interval '1 month')
             AND gld_buy_date < date_trunc('month', current_date)
            THEN gld_gain_loss_amt
            ELSE 0
        END
    ) AS LM_PL

FROM final_agg
GROUP BY user_id),

--- brokerage
brokerage AS (
    SELECT CAST(a.user_id AS VARCHAR) AS user_id,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '10 days' THEN a.brokerage ELSE 0 END) AS brokerage_10d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '30 days' THEN a.brokerage ELSE 0 END) AS brokerage_30d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '60 days' THEN a.brokerage ELSE 0 END) AS brokerage_60d,
           SUM(CASE WHEN date(a.order_date) BETWEEN date(b.first_trade_date) AND date(b.first_trade_date) + INTERVAL '90 days' THEN a.brokerage ELSE 0 END) AS brokerage_90d,
           SUM(CASE WHEN date(a.order_date) > date(b.first_trade_date) + INTERVAL '90 days'                                                                 THEN a.brokerage ELSE 0 END) AS brokerage_after_90d,
           SUM(brokerage)                                                                                                                                     AS cltv,
           COUNT(DISTINCT to_char(date(order_date), 'yyyy-mm'))                                                                                              AS hmt
    FROM analytics_team.user_wise_brokerage_daily AS a
    JOIN user_onboarding_base AS b
      ON CAST(a.user_id AS VARCHAR) = CAST(b.user_id AS VARCHAR)
    GROUP BY 1
),

--- client brokerage plan
plan AS (
    SELECT DISTINCT CAST(b.user_id AS VARCHAR) AS user_id,
                    a.plan_id AS bkge_plan
    FROM dbo.client_brokerage_profile a
    JOIN ucc b ON CAST(a.party_code AS VARCHAR) = CAST(b.equity_ucc AS VARCHAR)
    WHERE a.to_date LIKE '2049%'
),

ledger AS (
    SELECT DISTINCT CAST(n.user_id AS VARCHAR)        AS user_id,
                    CAST(n.equity_ucc AS VARCHAR)      AS equity_ucc,
                    CAST(m.vdt_running_bal AS BIGINT)  AS ledger
    FROM (
        SELECT ucc, vdt_running_bal,
               ROW_NUMBER() OVER (PARTITION BY ucc ORDER BY voucher_date DESC, sno DESC) AS rnk
        FROM dbo.ledger_staging_new
    ) m
    JOIN ucc n ON CAST(m.ucc AS VARCHAR) = CAST(n.equity_ucc AS VARCHAR)
    WHERE m.rnk = 1
),

subs AS (
    SELECT DISTINCT CAST(a.user_id AS VARCHAR) AS user_id,
                    subs_plan_status, duration, plan_end_date
    FROM (
        SELECT CAST(customer_id AS VARCHAR) AS user_id,
               plan_status AS subs_plan_status,
               plan_end_date, plan_id,
               ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY created_at DESC) AS rnk
        FROM subscription.customer_plan
        WHERE plan_status <> 'CANCELLED'
          AND CAST(customer_id AS VARCHAR) IN (
              SELECT DISTINCT CAST(user_id AS VARCHAR)
              FROM user_onboarding_base
              WHERE first_trade_date IS NOT NULL
          )
    ) a
    LEFT JOIN subscription.subscription_plan b ON a.plan_id = b.id
    WHERE a.rnk = 1
),

mf_sip_active AS (
    SELECT CAST(pm_user_id AS VARCHAR) AS user_id,
           MAX(transaction_date)        AS last_sip_date
    FROM mf_transaction
    WHERE pm_transaction_type   = 'PURCHASE'
      AND pm_investment_type    IN ('SIP')
      AND pm_transaction_status = 'SUCCESS'
    GROUP BY 1
),

last_margin_value AS (
    SELECT CAST(user_id AS VARCHAR) AS user_id,
           last_margin_value
    FROM (
        SELECT CAST(client_id AS VARCHAR)                                                  AS user_id,
               avg_traded_price * traded_qty                                               AS last_margin_value,
               ROW_NUMBER() OVER (PARTITION BY client_id ORDER BY good_till_days_date DESC) AS rnk
        FROM order_summary
        WHERE product    = 'M'
          AND traded_qty > 0
          AND status     = 'Traded'
    )
    WHERE rnk = 1
),

fms_txn AS (
    SELECT CAST(user_id AS VARCHAR) AS user_id,
           last_funds_added_amt
    FROM (
        SELECT CAST(customer_id AS VARCHAR) AS user_id,
               ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY created_at DESC) AS rnk,
               amount AS last_funds_added_amt
        FROM eq_fms.fms_txn
        WHERE fms_txn_type    = 'C'
          AND payment_status  = 'S'
    )
    WHERE rnk = 1
),

max_visit_30 AS (
    SELECT CAST(user_id AS VARCHAR)              AS user_id,
           COUNT(DISTINCT date(visited_date))     AS number_of_app_visited30
    FROM activity
    WHERE date(visited_date) >= date(getdate()) - 30
    GROUP BY 1
),

bonds_last_date AS (
    SELECT CAST(client_id AS VARCHAR)            AS user_id,
           date(MAX(good_till_days_date))         AS bond_last_date
    FROM order_summary
    WHERE traded_qty > 0
      AND isin IN (SELECT isin FROM analytics_team.bonds_isin_ebu4_2)
    GROUP BY 1
),

sgb AS (
    SELECT CAST(client_id AS VARCHAR)            AS user_id,
           date(MAX(good_till_days_date))         AS sgb_last_date
    FROM order_summary
    WHERE status     = 'Traded'
      AND traded_qty >= 1
      AND isin IN (
          'IN0020150085','IN0020150101','IN0020150119','IN0020160027','IN0020160043',
          'IN0020160076','IN0020160126','IN0020170018','IN0020170034','IN0020170059',
          'IN0020170067','IN0020170075','IN0020170083','IN0020170091','IN0020170109',
          'IN0020170117','IN0020170125','IN0020170133','IN0020170141','IN0020170158',
          'IN0020170166','IN0020180033','IN0020180249','IN0020180314','IN0020180389',
          'IN0020180462','IN0020180561','IN0020190073','IN0020190081','IN0020190107',
          'IN0020190115','IN0020190370','IN0020190388','IN0020190461','IN0020190537',
          'IN0020190545','IN0020190552','IN0020200062','IN0020200088','IN0020200104',
          'IN0020200146','IN0020200161','IN0020200195','IN0020200203','IN0020200286',
          'IN0020200377','IN0020200385','IN0020200393','IN0020200427','IN0020210053',
          'IN0020210061','IN0020210087','IN0020210111','IN0020210129','IN0020210145',
          'IN0020210178','IN0020210228','IN0020210236','IN0020210319','IN0020220045',
          'IN0020220078','IN0020220110','IN0020220169'
      )
    GROUP BY 1
),

nps AS (
    SELECT CAST(user_id AS VARCHAR) AS user_id,
           SUM(total_current_value)  AS nps_aum
    FROM nps_portfolio.nps_schemeview
    GROUP BY 1
),

last_elss_date AS (
    SELECT DISTINCT CAST(pm_user_id AS VARCHAR) AS user_id,
                    date(MAX(transaction_date))  AS last_elss_date
    FROM mf_transaction
    WHERE scheme_category_id = 39
    GROUP BY 1
),

dormant_dt AS (
    SELECT CAST(user_id AS VARCHAR) AS user_id,
           MAX(date(created_at))    AS dormant_dt
    FROM mf_paytmmoney.bo_request_queue
    WHERE request_type = 'DEACTIVATE'
    GROUP BY 1
),

rekyc_dt AS (
    SELECT CAST(user_id AS VARCHAR) AS user_id,
           MAX(date(updated_at))    AS rekyc_dt
    FROM mf_kyc.kyc_account_modification_request
    WHERE state        = 'SUCCESS'
      AND request_type = 'REKYC'
    GROUP BY 1
),

rekyc_init AS (
    SELECT CAST(user_id AS VARCHAR) AS user_id,
           MAX(date(created_at))    AS rekyc_init
    FROM mf_kyc.kyc_account_modification_request
    WHERE request_type = 'REKYC'
    GROUP BY 1
),

app_active AS (
    SELECT CAST(user_id AS VARCHAR) AS user_id,
           pml_app_active
    FROM (
        SELECT CAST(user_id AS VARCHAR) AS user_id,
               active AS pml_app_active,
               ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY created_at DESC) AS rnk
        FROM mf_communication.communication_user_device_mapping
    )
    WHERE rnk = 1
),

ebu AS (
    SELECT client_id::VARCHAR AS user_id,
           CASE
               WHEN to_char(ftd, 'yyyy-mm') = to_char(add_months(getdate(),  -1), 'yyyy-mm') THEN 'm1'
               WHEN to_char(ftd, 'yyyy-mm') = to_char(add_months(getdate(),  -2), 'yyyy-mm') THEN 'm2'
               WHEN to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate(),  -1), 'yyyy-mm') THEN 'repeat'
               WHEN to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate(),  -2), 'yyyy-mm') THEN 'react_m2'
               WHEN to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate(),  -3), 'yyyy-mm') THEN 'react_m3'
               WHEN to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate(),  -4), 'yyyy-mm') THEN 'react_m4'
               WHEN to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate(),  -5), 'yyyy-mm') THEN 'react_m5'
               WHEN to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate(),  -6), 'yyyy-mm') THEN 'react_m6'
               WHEN to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate(),  -7), 'yyyy-mm') THEN 'react_m7'
               WHEN to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate(),  -8), 'yyyy-mm') THEN 'react_m8'
               WHEN to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate(),  -9), 'yyyy-mm') THEN 'react_m9'
               WHEN to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate(), -10), 'yyyy-mm') THEN 'react_m10'
               WHEN to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate(), -11), 'yyyy-mm') THEN 'react_m11'
               WHEN to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate(), -12), 'yyyy-mm') THEN 'react_m12'
               WHEN to_char(ltd, 'yyyy-mm') <  to_char(add_months(getdate(), -12), 'yyyy-mm') THEN 'dormant'
           END AS stage,
           CASE
               WHEN to_char(ftd, 'yyyy-mm') IN (
                        to_char(add_months(getdate(), -1), 'yyyy-mm'),
                        to_char(add_months(getdate(), -2), 'yyyy-mm')
                    )                                                                            THEN 'm1_m2'
               WHEN to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate(),  -1), 'yyyy-mm')   THEN 'repeat'
               WHEN to_char(ltd, 'yyyy-mm') <= to_char(add_months(getdate(),  -2), 'yyyy-mm')
                AND to_char(ltd, 'yyyy-mm') >= to_char(add_months(getdate(), -12), 'yyyy-mm')  THEN 'Business_react'
               WHEN to_char(ltd, 'yyyy-mm') <  to_char(add_months(getdate(), -12), 'yyyy-mm') THEN 'Dormant'
           END AS user_type,
           ltd AS business_dmt_dt
    FROM (
        SELECT client_id::VARCHAR                                                   AS client_id,
               MIN(good_till_days_date::DATE)                                                AS ftd,
               MAX(good_till_days_date::DATE)                                                AS ltd
        FROM order_summary
        WHERE traded_qty > 0
          AND date(good_till_days_date) < date(to_char(add_months(current_date, 0), 'yyyy-mm-01'))
        GROUP BY 1
    )
),

--- *** NEW: dob / gender / city / state / kra_flag / income_range / tier ***
user_demographics AS (
    SELECT DISTINCT user_id::VARCHAR AS user_id,
                    dob,
                    gender,
                    city,
                    state,
                    kra_flag,
                    income_range,
                    tier
    FROM analytics_team.user_dob_gender_details
),

----------- main query
mf_transacted_users AS (
    SELECT DISTINCT pm_user_id::VARCHAR AS user_id FROM mf_transaction
),

tnc AS (
    SELECT DISTINCT user_id::VARCHAR AS user_id 
    FROM mf_paytmmoney.user_tnc_accept
    WHERE tnc_id in ('33','28')

),

-- pml_app AS (
--     SELECT CAST(user_id AS VARCHAR) AS user_id,
--           MAX(CASE WHEN active = 1 THEN 1 ELSE 0 END) AS has_pml_app
--     FROM mf_communication.communication_user_device_mapping
--     GROUP BY 1
-- )


latest_app_info AS (
    SELECT CAST(user_id AS VARCHAR) AS user_id,
           app_version,
           app_platform
    FROM (
        SELECT CAST(user_id AS VARCHAR) AS user_id,
               json_extract_path_text(enc_x_user_agent, 'app_version') AS app_version,
               json_extract_path_text(enc_x_user_agent, 'platform')     AS app_platform,
               ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY created_at DESC) AS rnk
        FROM pf_analytics.user_activity_track
        WHERE json_extract_path_text(enc_x_user_agent, 'app_version') IS NOT NULL
          AND json_extract_path_text(enc_x_user_agent, 'app_version') NOT LIKE '%-%'
    )
    WHERE rnk = 1
)

select * into analytics_team.ever_traded_users_behavoiour4_app_ver from 
(SELECT
    base.user_id,
    utd.first_trade_date::date      AS first_trade_date,
    CASE
    WHEN utd.first_trade_date IS NULL THEN NULL
    WHEN DATEDIFF(day, date(utd.first_trade_date), date(getdate())) <= 7  THEN '1-7 Days'
    WHEN DATEDIFF(day, date(utd.first_trade_date), date(getdate())) <= 15 THEN '8-15 days'
    WHEN DATEDIFF(day, date(utd.first_trade_date), date(getdate())) <= 30 THEN '16-30 Days'
    WHEN DATEDIFF(day, date(utd.first_trade_date), date(getdate())) <= 60 THEN '30-60 Day'
    WHEN DATEDIFF(day, date(utd.first_trade_date), date(getdate())) <= 90 THEN '60-90 Days'
    ELSE '+90 Days'
    END AS first_trade_bucket,
    utd.last_trade_date::date       AS last_trade_date,
    utd.eq_last_trade_date::date     AS eq_last_trade_date,
    utd.fo_last_trade_date::date     AS fo_last_trade_date,
    utd.first_mf_transacted::date   AS first_mf_transacted,
    utd.last_mf_transacted::date     AS last_mf_transacted,
    dd.dormant_dt::date              AS dormant_dt,
    ri.rekyc_init::date              AS rekyc_init,
    rk.rekyc_dt::date                AS rekyc_dt,
    e.business_dmt_dt::date          AS business_dmt_dt,
    eq.eq_aum,
    eq.stocks,
    mf.mf_aum,
    n.nps_aum,
    o.eq_orders_10d,
    o.eq_orders_30d,
    o.eq_orders_60d,
    o.eq_orders_90d,
    o.eq_orders_after_90d,
    o.eq_orders,
    o.LM_eq_orders,
    o.CM_eq_orders,
    o.fo_orders_10d,
    o.fo_orders_30d,
    o.fo_orders_60d,
    o.fo_orders_90d,
    o.fo_orders_after_90d,
    o.fo_orders,
    o.LM_fo_orders,
    o.CM_fo_orders,
    o.int_orders_10d,
    o.int_orders_30d,
    o.int_orders_60d,
    o.int_orders_90d,
    o.int_orders_after_90d,
    o.cash_orders_10d,
    o.cash_orders_30d,
    o.cash_orders_60d,
    o.cash_orders_90d,
    o.cash_orders_after_90d,
    o.mtf_orders_10d,
    o.mtf_orders_30d,
    o.mtf_orders_60d,
    o.mtf_orders_90d,
    o.mtf_orders_after_90d,
    o.lm_mtf_orders,
    o.cm_mtf_orders,
    pl.LM_PL,
    pl.Ov_PL,
    CASE WHEN mtu.user_id IS NOT NULL THEN 'yes' ELSE 'no' END AS Mf_txncted,
    CASE WHEN sip.user_id IS NOT NULL THEN 'yes' ELSE 'no' END AS active_sip,
    i.last_ipo_date,
    fcb.pml_class,
    al.last_visited_date::date     AS last_visited_date,
    uo.channel,
    bh.BOND_Holdings,
    br.brokerage_10d,
    br.brokerage_30d,
    br.brokerage_60d,
    br.brokerage_90d,
    br.brokerage_after_90d,
    br.cltv,
    br.hmt,
    p.bkge_plan,
    uo.source,
    uo.status,
    l.ledger,
    s.subs_plan_status,
    s.duration,
    s.plan_end_date::date           AS plan_end_date,
    sip_a.last_sip_date,
    mv.last_margin_value,
    ft.last_funds_added_amt,
    a30.number_of_app_visited30,
    bld.bond_last_date,
    sg.sgb_last_date,
    led.last_elss_date,
    e.stage,
    e.user_type,
    aa.pml_app_active,
    
    ud.dob,
    ud.gender,
    ud.city,
    ud.state,
    ud.kra_flag,
    ud.income_range,
    ud.tier,
    -- *** NEW columns ***
    CASE WHEN tnc.user_id IS NOT NULL THEN 'yes' ELSE 'no' END AS tnc_accepted,
    
    lai.app_platform,                        -- NEW
    lai.app_version,
    
    
    getdate()::date               AS updated_at

FROM ebu_base base

LEFT JOIN user_onboarding_base  uob ON base.user_id = CAST(uob.user_id  AS VARCHAR)
LEFT JOIN ucc                   u   ON base.user_id = u.user_id
LEFT JOIN user_trade_dates      utd ON base.user_id = utd.user_id
LEFT JOIN mf_transacted_users   mtu ON base.user_id = mtu.user_id
LEFT JOIN eq_aum                eq  ON base.user_id = eq.user_id
LEFT JOIN mf_aum                mf  ON base.user_id = mf.user_id
LEFT JOIN orders                o   ON base.user_id = o.user_id
LEFT JOIN sip                   sip ON base.user_id = sip.user_id
LEFT JOIN final_category_bucket fcb ON base.user_id = fcb.user_id
LEFT JOIN max_visit             al  ON base.user_id = al.user_id
LEFT JOIN max_visit_30          a30 ON base.user_id = a30.user_id
LEFT JOIN user_onboarding       uo  ON base.user_id = uo.user_id
LEFT JOIN bond_holding          bh  ON base.user_id = bh.user_id
LEFT JOIN ipo                   i   ON base.user_id = i.user_id
LEFT JOIN pnl                   pl  ON base.user_id = pl.user_id
LEFT JOIN brokerage             br  ON base.user_id = br.user_id
LEFT JOIN plan                  p   ON base.user_id = p.user_id
LEFT JOIN ledger                l   ON base.user_id = l.user_id
LEFT JOIN subs                  s   ON base.user_id = s.user_id
LEFT JOIN last_margin_value     mv  ON base.user_id = mv.user_id
LEFT JOIN fms_txn               ft  ON base.user_id = ft.user_id
LEFT JOIN bonds_last_date       bld ON base.user_id = bld.user_id
LEFT JOIN sgb                   sg  ON base.user_id = sg.user_id
LEFT JOIN nps                   n   ON base.user_id = n.user_id
LEFT JOIN last_elss_date        led ON base.user_id = led.user_id
LEFT JOIN dormant_dt            dd  ON base.user_id = dd.user_id
LEFT JOIN rekyc_dt              rk  ON base.user_id = rk.user_id
LEFT JOIN rekyc_init            ri  ON base.user_id = ri.user_id
LEFT JOIN app_active            aa  ON base.user_id = aa.user_id
LEFT JOIN ebu                   e   ON base.user_id = e.user_id
LEFT JOIN mf_sip_active         sip_a ON base.user_id = sip_a.user_id
LEFT JOIN user_demographics     ud  ON base.user_id = ud.user_id
-- *** NEW join ***
LEFT JOIN tnc                   tnc ON base.user_id = tnc.user_id
LEFT JOIN latest_app_info  lai ON base.user_id = lai.user_id

)

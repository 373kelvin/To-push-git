-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-tbl_au_t5_kpi_daily
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-tbl_au_t5_kpi_daily
-- fetched_at: 2026-06-30 04:27:26
--
-- https://redash-mf.paytmmoney.com/queries/22110

-- CREATE TABLE analytics_team.tbl_au_t5_kpi_daily AS

truncate table analytics_team.tbl_au_t5_kpi_daily;

insert into analytics_team.tbl_au_t5_kpi_daily 

WITH
date_spine AS (
    SELECT DISTINCT DATE(good_till_days_date) AS day
    FROM eq_summary.ORDER_SUMMARY
      WHERE product = 'T'
      AND traded_qty > 0
      AND exch_order_no != 0
),
base AS (
    SELECT
        DATE(good_till_days_date) AS day,
        client_id,
        exch_order_no,
        traded_qty,
        avg_traded_price,
        txn_type
    FROM eq_summary.ORDER_SUMMARY
    WHERE product = 'T'
      AND traded_qty > 0
      AND exch_order_no != 0
),
activity_cte AS (
    SELECT
        day,
        COUNT(DISTINCT client_id)                                              AS mtu,
        COUNT(DISTINCT exch_order_no)                                          AS total_orders,
        COUNT(DISTINCT CASE WHEN txn_type = 'B' THEN exch_order_no END)        AS buy_orders,
        COUNT(DISTINCT CASE WHEN txn_type = 'S' THEN exch_order_no END)        AS sell_orders,
        SUM(traded_qty * avg_traded_price)                                     AS turnover_inr,
        SUM(CASE WHEN txn_type = 'B' THEN traded_qty * avg_traded_price END)   AS buy_turnover_inr,
        SUM(CASE WHEN txn_type = 'S' THEN traded_qty * avg_traded_price END)   AS sell_turnover_inr
    FROM base
    GROUP BY 1
),
first_time_users AS (
    SELECT
        DATE(first_order_date) AS day,
        COUNT(DISTINCT client_id) AS new_users
    FROM (
        SELECT client_id, MIN(good_till_days_date) AS first_order_date
        FROM eq_summary.ORDER_SUMMARY
        WHERE product = 'T'
          AND traded_qty > 0
          AND exch_order_no != 0
        GROUP BY 1
    ) t
    GROUP BY 1
),
repeat_users_cte AS (
    SELECT day, COUNT(DISTINCT client_id) AS repeat_users
    FROM (
        SELECT day, client_id, COUNT(DISTINCT exch_order_no) AS n_orders
        FROM base
        GROUP BY 1, 2
    ) x
    WHERE n_orders > 1
    GROUP BY 1
),
brokerage_base AS (
    SELECT
        DATE(a.good_till_days_date) AS day,
        a.client_id::varchar        AS user_id,
        a.exch_order_no
    FROM eq_summary.ORDER_SUMMARY a
    WHERE product = 'T'
      AND traded_qty > 0
      AND exch_order_no != 0
      AND DATE(good_till_days_date) >= DATEADD(day, -90, CURRENT_DATE)
),
brokerage_map AS (
    SELECT
        vct.exchange_order_no,
        uod.user_id,
        SUM(vct.brokerage) AS brokerage
    FROM dbo.vw_cls_trade vct
    LEFT JOIN mf_paytmmoney.user_onboarding_details uod
        ON vct.ucc = uod.equity_ucc
    GROUP BY 1, 2
),
brokerage_cte AS (
    SELECT
        b.day,
        SUM(COALESCE(m.brokerage, 0)) AS brokerage
    FROM brokerage_base b
    LEFT JOIN brokerage_map m
        ON b.exch_order_no = m.exchange_order_no
      AND b.user_id       = m.user_id
    GROUP BY 1
),
t5_ucc_set AS (
    SELECT DISTINCT uod.equity_ucc AS party_code
    FROM eq_summary.order_summary os
    LEFT JOIN mf_paytmmoney.user_onboarding_details uod
        ON os.client_id::varchar = uod.user_id
    WHERE os.client_id !~ '[a-zA-Z]+'
      AND os.product = 'T'
      AND os.traded_qty > 0
),
interest_funded_cte AS (
    SELECT
        DATE(dpc_date)                  AS day,
        SUM(dpc_charges)                AS interest,
        SUM(dpc_charges) * 365 / 0.18   AS funded_amount
    FROM analytics_team.user_dpc_charges_history
    WHERE party_code IN (SELECT party_code FROM t5_ucc_set)
      AND DATE(dpc_date) >= DATEADD(day, -90, CURRENT_DATE)
    GROUP BY 1
),
user_last_trade AS (
    SELECT client_id, MAX(DATE(good_till_days_date)) AS last_trade_day
    FROM eq_summary.ORDER_SUMMARY
    WHERE product = 'T'
      AND traded_qty > 0
      AND exch_order_no != 0
    GROUP BY 1
),
no_activity_30d AS (
    SELECT d.day, COUNT(DISTINCT u.client_id) AS users_inactive_30d
    FROM date_spine d
    JOIN user_last_trade u
      ON u.last_trade_day < DATEADD(day, -30, d.day)
    GROUP BY 1
)
SELECT
    d.day                                                                       AS date,

    COALESCE(a.mtu, 0)                                                          AS t5_ordering_users,
    COALESCE(f.new_users, 0)                                                    AS t5_first_trade_users,
    COALESCE(r.repeat_users, 0)                                                 AS t5_repeat_users,

    COALESCE(a.total_orders, 0)                                                 AS t5_total_orders,
    COALESCE(a.buy_orders, 0)                                                   AS t5_buy_orders,
    COALESCE(a.sell_orders, 0)                                                  AS t5_sell_orders,

    COALESCE(a.turnover_inr, 0)                                                 AS t5_turnover,
    COALESCE(a.buy_turnover_inr, 0)                                             AS t5_buy_turnover,
    COALESCE(a.sell_turnover_inr, 0)                                            AS t5_sell_turnover,

    COALESCE(b.brokerage, 0)                                                    AS t5_brokerage,
    COALESCE(ifc.interest, 0)                                                   AS t5_interest_earned,
    COALESCE(ifc.funded_amount, 0)                                              AS t5_funded_amount,

    CAST(NULL AS NUMERIC)                                                       AS t5_book_size,

    CASE WHEN COALESCE(a.mtu, 0)          = 0 THEN NULL
         ELSE a.total_orders::numeric / a.mtu END                               AS t5_orders_per_user,
    CASE WHEN COALESCE(a.total_orders, 0) = 0 THEN NULL
         ELSE a.turnover_inr::numeric / a.total_orders END                      AS t5_avg_ticket_size,
    CASE WHEN COALESCE(a.mtu, 0)          = 0 THEN NULL
         ELSE COALESCE(b.brokerage, 0)::numeric / a.mtu END                     AS t5_arpu,

    COALESCE(na.users_inactive_30d, 0)                                          AS t5_no_activity_30d

FROM date_spine d
LEFT JOIN activity_cte         a   ON d.day = a.day
LEFT JOIN first_time_users     f   ON d.day = f.day
LEFT JOIN repeat_users_cte     r   ON d.day = r.day
LEFT JOIN brokerage_cte        b   ON d.day = b.day
LEFT JOIN interest_funded_cte  ifc ON d.day = ifc.day
LEFT JOIN no_activity_30d      na  ON d.day = na.day
ORDER BY d.day DESC;

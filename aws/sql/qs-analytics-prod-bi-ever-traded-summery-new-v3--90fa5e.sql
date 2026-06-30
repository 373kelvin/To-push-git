-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-ever_traded_summery_new_v3
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-ever_traded_summery_new_v3
-- fetched_at: 2026-06-30 05:05:45
--
TRUNCATE TABLE analytics_team.ever_traded_summery_new_v3;

INSERT INTO analytics_team.ever_traded_summery_new_v3
WITH cte_order_base AS (
    SELECT
        client_id::VARCHAR AS user_id,
        segment,
        product_name,
        exch_order_no,
        traded_qty,
        product,
        avg_traded_price,
        DATE(good_till_days_date) AS trade_date,
        TO_CHAR(DATE(good_till_days_date), 'yyyy-mm') AS trade_month
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
),

mtf_trade as (
    SELECT
        *
    FROM cte_order_base
    Where product = 'F'
),

eq_trade as (
    SELECT
        *
    FROM cte_order_base
    Where segment = 'E'
),

fo_trade as (
    SELECT
        *
    FROM cte_order_base
    Where segment = 'D'
),

overall_trade_date AS (
    SELECT
        user_id,
        MIN(trade_date) AS first_trade,
        TO_CHAR(MIN(trade_date), 'yyyy-mm') AS first_trade_month
    FROM cte_order_base
    GROUP BY user_id
),

mtf_first_trade AS (
    SELECT
        user_id,
        MIN(trade_date) AS mtf_first_trade_date,
        TO_CHAR(MIN(trade_date), 'yyyy-mm') AS mtf_trade_month
    FROM cte_order_base
    WHERE product = 'F'
    GROUP BY user_id
),

fo_first_trade AS (
    SELECT
        user_id,
        MIN(trade_date) AS fo_first_trade_date,
        TO_CHAR(MIN(trade_date), 'yyyy-mm') AS fo_trade_month
    FROM cte_order_base
    WHERE segment = 'D'
    GROUP BY user_id
),

eq_first_trade AS (
    SELECT
        user_id,
        MIN(trade_date) AS eq_first_trade_date,
        TO_CHAR(MIN(trade_date), 'yyyy-mm') AS eq_trade_month
    FROM cte_order_base
    WHERE segment = 'E'
    GROUP BY user_id
),

brokerage as (
    SELECT
        b.user_id::varchar as user_id,
        a.exchange_order_no,
        a.ucc,
        a.brokerage_trade_date,
        SUM(a.brokerage) AS brokerage
    FROM (
        SELECT 
            ucc,
            exchange_order_no,
            DATE(trade_time) AS brokerage_trade_date,
            brokerage
        FROM dbo.vw_cls_trade
        WHERE brokerage IS NOT NULL

        UNION ALL

        SELECT 
            ucc,
            exchange_order_no,
            DATE(trade_time) AS brokerage_trade_date,
            brokerage
        FROM dbo.vw_cls_trade_fno
        WHERE brokerage IS NOT NULL
    ) a
    LEFT JOIN (
        SELECT 
            user_id,
            equity_ucc
        FROM mf_paytmmoney.user_onboarding_details
    ) b
        ON a.ucc = b.equity_ucc
    GROUP BY
        b.user_id,
        a.exchange_order_no,
        a.ucc,
        a.brokerage_trade_date
),

pii AS (
    SELECT
        user_id::varchar,
        gender,
        state,
        kra_flag,
        tier,
        CASE 
            WHEN DATEDIFF(year, dob, CURRENT_DATE) < 25 THEN '01 • Age 18–24'
            WHEN DATEDIFF(year, dob, CURRENT_DATE) BETWEEN 25 AND 34 THEN '02 • Age 25–30'
            WHEN DATEDIFF(year, dob, CURRENT_DATE) BETWEEN 35 AND 44 THEN '03 • Age 31–40'
            WHEN DATEDIFF(year, dob, CURRENT_DATE) BETWEEN 45 AND 54 THEN '04 • Age 41–50'
            WHEN DATEDIFF(year, dob, CURRENT_DATE) >= 55 THEN '05 • Age 50+'
            ELSE '06 • Unknown'
        END AS age,
        CASE
            WHEN LOWER(income_range) IN ('below_1_lakh','below1lakh','below_1_lac') THEN '01 • Below 1 Lakh'
            WHEN LOWER(income_range) IN ('1_to_5_lakh','1_5_lakh','1_to_5_lac') THEN '02 • 1–5 Lakh'
            WHEN LOWER(income_range) IN ('5_to_10_lakh','5_10_lakh','5_to_10_lac') THEN '03 • 5–10 Lakh'
            WHEN LOWER(income_range) IN ('10_to_25_lakh','10_25_lakh','10_to_25_lac') THEN '04 • 10–25 Lakh'
            WHEN LOWER(income_range) IN ('25_lakh_to_1_cr','25_lakh_to_1cr','25_lkh_to_1_cr') THEN '05 • 25 Lakh–1 Cr'
            WHEN LOWER(income_range) IN ('1_cr_to_5cr','1cr_to_5cr','1_to_5cr') THEN '06 • 1–5 Cr'
            WHEN LOWER(income_range) IN ('1_cr+','5cr+','5_crplus','5cr_plus') THEN '07 • 5 Cr+'
            ELSE '08 • Unspecified'
        END AS income_range
    FROM analytics_team.user_dob_gender_details
),

overall_trade as (
SELECT
    a.user_id,
    b.first_trade,
    b.first_trade_month,
    a.segment,
    a.product_name,
    a.exch_order_no,
    a.traded_qty,
    a.product,
    a.avg_traded_price,
    a.trade_date,
    a.trade_month,
    TO_CHAR(
        ADD_MONTHS(
            DATE_TRUNC('month', b.first_trade),
            MONTHS_BETWEEN(
                DATE_TRUNC('month', a.trade_date),
                DATE_TRUNC('month', b.first_trade)
            )::INT
        ),
        'Mon-YYYY'
    ) AS trade_cohort,
    c.ucc,
    c.exchange_order_no,
    c.brokerage_trade_date,
    c.brokerage,
    d.gender,
    d.state,
    d.kra_flag,
    d.tier,
    d.age,
    d.income_range
FROM cte_order_base a
JOIN overall_trade_date b
    ON a.user_id = b.user_id
LEFT JOIN brokerage c
    ON a.exch_order_no = c.exchange_order_no
   AND a.trade_date = c.brokerage_trade_date
   AND a.user_id = c.user_id
LEFT JOIN pii d
    ON a.user_id = d.user_id
),

mtf_final as (
SELECT
    a.user_id,
    b.mtf_first_trade_date,
    b.mtf_trade_month,
    a.segment,
    a.product_name,
    a.exch_order_no,
    a.traded_qty,
    a.product,
    a.avg_traded_price,
    a.trade_date,
    a.trade_month,
    TO_CHAR(
        ADD_MONTHS(
            DATE_TRUNC('month', b.mtf_first_trade_date),
            MONTHS_BETWEEN(
                DATE_TRUNC('month', a.trade_date),
                DATE_TRUNC('month', b.mtf_first_trade_date)
            )::INT
        ),
        'Mon-YYYY'
    ) AS trade_cohort,
    c.ucc,
    c.exchange_order_no,
    c.brokerage_trade_date,
    c.brokerage,
    d.gender,
    d.state,
    d.kra_flag,
    d.tier,
    d.age,
    d.income_range
FROM mtf_trade a
JOIN mtf_first_trade b
    ON a.user_id = b.user_id
LEFT JOIN brokerage c
    ON a.exch_order_no = c.exchange_order_no
   AND a.trade_date = c.brokerage_trade_date
   AND a.user_id = c.user_id
LEFT JOIN pii d
    ON a.user_id = d.user_id
),

fo_final as (
SELECT
    a.user_id,
    b.fo_first_trade_date,
    b.fo_trade_month,
    a.segment,
    a.product_name,
    a.exch_order_no,
    a.traded_qty,
    a.product,
    a.avg_traded_price,
    a.trade_date,
    a.trade_month,
    TO_CHAR(
        ADD_MONTHS(
            DATE_TRUNC('month', b.fo_first_trade_date),
            MONTHS_BETWEEN(
                DATE_TRUNC('month', a.trade_date),
                DATE_TRUNC('month', b.fo_first_trade_date)
            )::INT
        ),
        'Mon-YYYY'
    ) AS trade_cohort,
    c.ucc,
    c.exchange_order_no,
    c.brokerage_trade_date,
    c.brokerage,
    d.gender,
    d.state,
    d.kra_flag,
    d.tier,
    d.age,
    d.income_range
FROM fo_trade a
JOIN fo_first_trade b
    ON a.user_id = b.user_id
LEFT JOIN brokerage c
    ON a.exch_order_no = c.exchange_order_no
   AND a.trade_date = c.brokerage_trade_date
   AND a.user_id = c.user_id
LEFT JOIN pii d
    ON a.user_id = d.user_id
),

eq_final as (
SELECT
    a.user_id,
    b.eq_first_trade_date,
    b.eq_trade_month,
    a.segment,
    a.product_name,
    a.exch_order_no,
    a.traded_qty,
    a.product,
    a.avg_traded_price,
    a.trade_date,
    a.trade_month,
    TO_CHAR(
        ADD_MONTHS(
            DATE_TRUNC('month', b.eq_first_trade_date),
            MONTHS_BETWEEN(
                DATE_TRUNC('month', a.trade_date),
                DATE_TRUNC('month', b.eq_first_trade_date)
            )::INT
        ),
        'Mon-YYYY'
    ) AS trade_cohort,
    c.ucc,
    c.exchange_order_no,
    c.brokerage_trade_date,
    c.brokerage,
    d.gender,
    d.state,
    d.kra_flag,
    d.tier,
    d.age,
    d.income_range
FROM eq_trade a
JOIN eq_first_trade b
    ON a.user_id = b.user_id
LEFT JOIN brokerage c
    ON a.exch_order_no = c.exchange_order_no
   AND a.trade_date = c.brokerage_trade_date
   AND a.user_id = c.user_id
LEFT JOIN pii d
    ON a.user_id = d.user_id
)

SELECT * FROM (
SELECT 
    'overall' AS flag,
    first_trade_month,
    gender,
    age,
    state,
    kra_flag,
    tier,
    income_range,
    trade_cohort,
    COUNT(DISTINCT user_id) AS users,
    COUNT(DISTINCT exch_order_no) AS orders,
    SUM(traded_qty * avg_traded_price) AS turnover,
    SUM(brokerage) AS brokerage
FROM overall_trade
GROUP BY 1,2,3,4,5,6,7,8,9

UNION ALL

SELECT 
    'mtf' AS flag,
    TO_CHAR(mtf_first_trade_date, 'yyyy-mm') AS first_trade_month,
    gender,
    age,
    state,
    kra_flag,
    tier,
    income_range,
    trade_cohort,
    COUNT(DISTINCT user_id) AS users,
    COUNT(DISTINCT exch_order_no) AS orders,
    SUM(traded_qty * avg_traded_price) AS turnover,
    SUM(brokerage) AS brokerage
FROM mtf_final
GROUP BY 1,2,3,4,5,6,7,8,9

UNION ALL

SELECT 
    'fo' AS flag,
    TO_CHAR(fo_first_trade_date, 'yyyy-mm') AS first_trade_month,
    gender,
    age,
    state,
    kra_flag,
    tier,
    income_range,
    trade_cohort,
    COUNT(DISTINCT user_id) AS users,
    COUNT(DISTINCT exch_order_no) AS orders,
    SUM(traded_qty * avg_traded_price) AS turnover,
    SUM(brokerage) AS brokerage
FROM fo_final
GROUP BY 1,2,3,4,5,6,7,8,9

UNION ALL

SELECT 
    'eq' AS flag,
    TO_CHAR(eq_first_trade_date, 'yyyy-mm') AS first_trade_month,
    gender,
    age,
    state,
    kra_flag,
    tier,
    income_range,
    trade_cohort,
    COUNT(DISTINCT user_id) AS users,
    COUNT(DISTINCT exch_order_no) AS orders,
    SUM(traded_qty * avg_traded_price) AS turnover,
    SUM(brokerage) AS brokerage
FROM eq_final
GROUP BY 1,2,3,4,5,6,7,8,9
);

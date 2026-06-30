-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-v5_extended
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-v5_extended
-- fetched_at: 2026-06-30 04:31:13
--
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
        exchange_order_creation_time,
        TO_CHAR(DATE(good_till_days_date), 'yyyy-mm') AS trade_month
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
),

mtf_trade AS (
    SELECT * FROM cte_order_base WHERE product = 'F'
),

eq_trade AS (
    SELECT * FROM cte_order_base WHERE segment = 'E'
),

fo_trade AS (
    SELECT * FROM cte_order_base WHERE segment = 'D'
),

--------------------------------------------------
overall_trade_date AS (
SELECT
    user_id,
    trade_date AS first_trade,
    TO_CHAR(trade_date,'yyyy-mm') AS first_trade_month,
    traded_qty*avg_traded_price AS first_trade_value,
    CASE 
        WHEN traded_qty*avg_traded_price < 1000 THEN '01 • <1K'
        WHEN traded_qty*avg_traded_price BETWEEN 1000 AND 5000 THEN '02 • 1K-5K'
        WHEN traded_qty*avg_traded_price BETWEEN 5001 AND 10000 THEN '03 • 5K-10K'
        ELSE '04 • 10K+'
    END AS first_trade_value_bucket
FROM (
    SELECT
        user_id,
        trade_date,
        traded_qty,
        avg_traded_price,
        ROW_NUMBER() OVER (
            PARTITION BY user_id 
            ORDER BY exchange_order_creation_time
        ) AS row_num
    FROM cte_order_base
)t
WHERE row_num = 1
),

mtf_first_trade AS (
SELECT
    user_id,
    trade_date AS mtf_first_trade,
    TO_CHAR(trade_date,'yyyy-mm') AS mtf_first_trade_month,
    traded_qty*avg_traded_price AS mtf_first_trade_value,
    CASE 
        WHEN traded_qty*avg_traded_price < 1000 THEN '01 • <1K'
        WHEN traded_qty*avg_traded_price BETWEEN 1000 AND 5000 THEN '02 • 1K-5K'
        WHEN traded_qty*avg_traded_price BETWEEN 5001 AND 10000 THEN '03 • 5K-10K'
        ELSE '04 • 10K+'
    END AS first_trade_value_bucket
FROM (
    SELECT
        user_id,
        trade_date,
        traded_qty,
        avg_traded_price,
        ROW_NUMBER() OVER (
            PARTITION BY user_id 
            ORDER BY exchange_order_creation_time
        ) AS row_num
    FROM cte_order_base
    WHERE product='F'
)t
WHERE row_num = 1
),

fo_first_trade AS (
SELECT
    user_id,
    trade_date AS fo_first_trade,
    TO_CHAR(trade_date,'yyyy-mm') AS fo_first_trade_month,
    traded_qty*avg_traded_price AS fo_first_trade_value,
    CASE 
        WHEN traded_qty*avg_traded_price < 1000 THEN '01 • <1K'
        WHEN traded_qty*avg_traded_price BETWEEN 1000 AND 5000 THEN '02 • 1K-5K'
        WHEN traded_qty*avg_traded_price BETWEEN 5001 AND 10000 THEN '03 • 5K-10K'
        ELSE '04 • 10K+'
    END AS first_trade_value_bucket
FROM (
    SELECT
        user_id,
        trade_date,
        traded_qty,
        avg_traded_price,
        ROW_NUMBER() OVER (
            PARTITION BY user_id 
            ORDER BY exchange_order_creation_time
        ) AS row_num
    FROM cte_order_base
    WHERE segment='D'
)t
WHERE row_num = 1
),

eq_first_trade AS (
SELECT
    user_id,
    trade_date AS eq_first_trade,
    TO_CHAR(trade_date,'yyyy-mm') AS eq_first_trade_month,
    traded_qty*avg_traded_price AS eq_first_trade_value,
    CASE 
        WHEN traded_qty*avg_traded_price < 1000 THEN '01 • <1K'
        WHEN traded_qty*avg_traded_price BETWEEN 1000 AND 5000 THEN '02 • 1K-5K'
        WHEN traded_qty*avg_traded_price BETWEEN 5001 AND 10000 THEN '03 • 5K-10K'
        ELSE '04 • 10K+'
    END AS first_trade_value_bucket
FROM (
    SELECT
        user_id,
        trade_date,
        traded_qty,
        avg_traded_price,
        ROW_NUMBER() OVER (
            PARTITION BY user_id 
            ORDER BY exchange_order_creation_time
        ) AS row_num
    FROM cte_order_base
    WHERE segment='E'
)t
WHERE row_num = 1
),

--------------------------------------------------
brokerage AS (
    SELECT
        b.user_id::varchar AS user_id,
        a.exchange_order_no,
        DATE(a.brokerage_trade_date) brokerage_trade_date,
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
            DATE(trade_time),
            brokerage
        FROM dbo.vw_cls_trade_fno
        WHERE brokerage IS NOT NULL
    ) a
    LEFT JOIN mf_paytmmoney.user_onboarding_details b
    ON a.ucc=b.equity_ucc
    GROUP BY 1,2,3
),

--------------------------------------------------
pii AS (
    SELECT
        user_id::varchar,
        gender,
        state,
        kra_flag,
        tier,
        CASE 
            WHEN DATEDIFF(year, dob, CURRENT_DATE) < 25 THEN '01 • Age 18–24'
            WHEN DATEDIFF(year, dob, CURRENT_DATE) BETWEEN 25 AND 34 THEN '02 • Age 25–34'
            WHEN DATEDIFF(year, dob, CURRENT_DATE) BETWEEN 35 AND 44 THEN '03 • Age 35–44'
            WHEN DATEDIFF(year, dob, CURRENT_DATE) BETWEEN 45 AND 54 THEN '04 • Age 45–54'
            WHEN DATEDIFF(year, dob, CURRENT_DATE) >= 55 THEN '05 • Age 55+'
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

--------------------------------------------------
funds_add AS (
SELECT 
       customer_id AS user_id,
       CASE 
           WHEN amount BETWEEN 1 AND 50 THEN '1-50'
           WHEN amount BETWEEN 51 AND 200 THEN '51-200'
           WHEN amount BETWEEN 201 AND 500 THEN '201-500'
           ELSE 'greater than 500'
       END AS amount_bucket
FROM (
        SELECT 
                customer_id,
                amount,
                ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY created_at) rn
        FROM eq_fms.fms_txn
        WHERE fms_txn_type='C'
        AND payment_status='S'
) t
WHERE rn=1
),

--------------------------------------------------
channel AS (
SELECT user_id,channel
FROM analytics_team.user_level_channel_new_attribution
),

mf_intent AS (
SELECT DISTINCT user_id::varchar
FROM mf_paytmmoney.user_onboarding_workflow_mapping
WHERE intent=1
),

active_sip AS (
SELECT DISTINCT user_id
FROM mf_transaction.mf_user_sip
WHERE status='ACTIVE'
),

mf AS (
SELECT DISTINCT pm_user_id AS user_id
FROM mf_transaction.mf_transaction
WHERE pm_payment_status='PAYMENTDONE'
AND pm_transaction_status='SUCCESS'
),

mf_aum AS (
SELECT 
    user_id,
    SUM(total_allocated_units*nav) AS mf_aum
FROM mf_portfolio.portfolio_schemeview a
LEFT JOIN mf_portfolio.portfolio_latest_nav_info b
ON a.isin=b.isin
WHERE total_allocated_units>0
GROUP BY 1
),

alt_base AS (
SELECT DISTINCT user_id,tier_flag
FROM analytics_team.combine_tier_updated
),

--------------------------------------------------
overall_trade AS (
SELECT
    a.user_id,
    b.first_trade,
    b.first_trade_month,
    b.first_trade_value,
    b.first_trade_value_bucket,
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
'Mon-YYYY') AS trade_cohort,

    c.brokerage,
    d.gender,
    d.state,
    d.kra_flag,
    d.tier,
    d.age,
    d.income_range,
    e.amount_bucket,
    g.channel,

    CASE WHEN h.user_id IS NOT NULL THEN 'mf_intent'
         ELSE 'eq_intent'
    END AS intent_flag,

    CASE WHEN i.user_id IS NOT NULL THEN 1 ELSE 0 END AS active_sip_flag,
    CASE WHEN j.user_id IS NOT NULL THEN 1 ELSE 0 END AS mf_investor_flag,

    k.mf_aum,
    l.tier_flag

FROM cte_order_base a
JOIN overall_trade_date b
ON a.user_id=b.user_id

LEFT JOIN brokerage c
ON a.exch_order_no=c.exchange_order_no
AND a.trade_date=c.brokerage_trade_date
AND a.user_id=c.user_id

LEFT JOIN pii d ON a.user_id=d.user_id
LEFT JOIN funds_add e ON a.user_id=e.user_id
LEFT JOIN channel g ON a.user_id=g.user_id
LEFT JOIN mf_intent h ON a.user_id=h.user_id
LEFT JOIN active_sip i ON a.user_id=i.user_id
LEFT JOIN mf j ON a.user_id=j.user_id
LEFT JOIN mf_aum k ON a.user_id=k.user_id
LEFT JOIN alt_base l ON a.user_id=l.user_id
),

mtf_final AS (
SELECT
    a.user_id,
    b.mtf_first_trade,
    b.mtf_first_trade_month,
    b.first_trade_value_bucket,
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
        DATE_TRUNC('month', b.mtf_first_trade),
        MONTHS_BETWEEN(
            DATE_TRUNC('month', a.trade_date),
            DATE_TRUNC('month', b.mtf_first_trade)
        )::INT
    ),
'Mon-YYYY') AS trade_cohort,

    c.brokerage,
    d.gender,
    d.state,
    d.kra_flag,
    d.tier,
    d.age,
    d.income_range,
    e.amount_bucket,
    g.channel,

    CASE WHEN h.user_id IS NOT NULL THEN 'mf_intent'
         ELSE 'eq_intent'
    END AS intent_flag,

    CASE WHEN i.user_id IS NOT NULL THEN 1 ELSE 0 END AS active_sip_flag,
    CASE WHEN j.user_id IS NOT NULL THEN 1 ELSE 0 END AS mf_investor_flag,

    k.mf_aum,
    l.tier_flag

FROM mtf_trade a
JOIN mtf_first_trade b
ON a.user_id=b.user_id

LEFT JOIN brokerage c
ON a.exch_order_no=c.exchange_order_no
AND a.trade_date=c.brokerage_trade_date
AND a.user_id=c.user_id

LEFT JOIN pii d ON a.user_id=d.user_id
LEFT JOIN funds_add e ON a.user_id=e.user_id
LEFT JOIN channel g ON a.user_id=g.user_id
LEFT JOIN mf_intent h ON a.user_id=h.user_id
LEFT JOIN active_sip i ON a.user_id=i.user_id
LEFT JOIN mf j ON a.user_id=j.user_id
LEFT JOIN mf_aum k ON a.user_id=k.user_id
LEFT JOIN alt_base l ON a.user_id=l.user_id
),

fo_final AS (
SELECT
    a.user_id,
    b.fo_first_trade,
    b.fo_first_trade_month,
    b.first_trade_value_bucket,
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
        DATE_TRUNC('month', b.fo_first_trade),
        MONTHS_BETWEEN(
            DATE_TRUNC('month', a.trade_date),
            DATE_TRUNC('month', b.fo_first_trade)
        )::INT
    ),
'Mon-YYYY') AS trade_cohort,

    c.brokerage,
    d.gender,
    d.state,
    d.kra_flag,
    d.tier,
    d.age,
    d.income_range,
    e.amount_bucket,
    g.channel,

    CASE WHEN h.user_id IS NOT NULL THEN 'mf_intent'
         ELSE 'eq_intent'
    END AS intent_flag,

    CASE WHEN i.user_id IS NOT NULL THEN 1 ELSE 0 END AS active_sip_flag,
    CASE WHEN j.user_id IS NOT NULL THEN 1 ELSE 0 END AS mf_investor_flag,

    k.mf_aum,
    l.tier_flag

FROM fo_trade a
JOIN fo_first_trade b
ON a.user_id=b.user_id

LEFT JOIN brokerage c
ON a.exch_order_no=c.exchange_order_no
AND a.trade_date=c.brokerage_trade_date
AND a.user_id=c.user_id

LEFT JOIN pii d ON a.user_id=d.user_id
LEFT JOIN funds_add e ON a.user_id=e.user_id
LEFT JOIN channel g ON a.user_id=g.user_id
LEFT JOIN mf_intent h ON a.user_id=h.user_id
LEFT JOIN active_sip i ON a.user_id=i.user_id
LEFT JOIN mf j ON a.user_id=j.user_id
LEFT JOIN mf_aum k ON a.user_id=k.user_id
LEFT JOIN alt_base l ON a.user_id=l.user_id
),

eq_final AS (
SELECT
    a.user_id,
    b.eq_first_trade,
    b.eq_first_trade_month,
    b.first_trade_value_bucket,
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
        DATE_TRUNC('month', b.eq_first_trade),
        MONTHS_BETWEEN(
            DATE_TRUNC('month', a.trade_date),
            DATE_TRUNC('month', b.eq_first_trade)
        )::INT
    ),
'Mon-YYYY') AS trade_cohort,

    c.brokerage,
    d.gender,
    d.state,
    d.kra_flag,
    d.tier,
    d.age,
    d.income_range,
    e.amount_bucket,
    g.channel,

    CASE WHEN h.user_id IS NOT NULL THEN 'mf_intent'
         ELSE 'eq_intent'
    END AS intent_flag,

    CASE WHEN i.user_id IS NOT NULL THEN 1 ELSE 0 END AS active_sip_flag,
    CASE WHEN j.user_id IS NOT NULL THEN 1 ELSE 0 END AS mf_investor_flag,

    k.mf_aum,
    l.tier_flag

FROM eq_trade a
JOIN eq_first_trade b
ON a.user_id=b.user_id

LEFT JOIN brokerage c
ON a.exch_order_no=c.exchange_order_no
AND a.trade_date=c.brokerage_trade_date
AND a.user_id=c.user_id

LEFT JOIN pii d ON a.user_id=d.user_id
LEFT JOIN funds_add e ON a.user_id=e.user_id
LEFT JOIN channel g ON a.user_id=g.user_id
LEFT JOIN mf_intent h ON a.user_id=h.user_id
LEFT JOIN active_sip i ON a.user_id=i.user_id
LEFT JOIN mf j ON a.user_id=j.user_id
LEFT JOIN mf_aum k ON a.user_id=k.user_id
LEFT JOIN alt_base l ON a.user_id=l.user_id
)

------------------------------------------------
SELECT * INTO analytics_team.ets_v5_extented from
(SELECT 
    'overall' AS flag,
    first_trade_month,
    gender,
    age,
    state,
    kra_flag,
    tier,
    income_range,
    trade_cohort,
    amount_bucket,
    first_trade_value_bucket,
    intent_flag,
    active_sip_flag,
    mf_investor_flag,
    mf_aum,
    tier_flag,
    COUNT(DISTINCT user_id) users,
    COUNT(DISTINCT exch_order_no) orders,
    SUM(traded_qty * avg_traded_price) turnover,
    SUM(brokerage) brokerage
FROM overall_trade
GROUP BY 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16

UNION ALL

SELECT 
    'mtf',
    mtf_first_trade_month as first_trade_month,
    gender,
    age,
    state,
    kra_flag,
    tier,
    income_range,
    trade_cohort,
    amount_bucket,
    first_trade_value_bucket,
    intent_flag,
    active_sip_flag,
    mf_investor_flag,
    mf_aum,
    tier_flag,
    COUNT(DISTINCT user_id),
    COUNT(DISTINCT exch_order_no),
    SUM(traded_qty * avg_traded_price),
    SUM(brokerage)
FROM mtf_final
GROUP BY 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16

UNION ALL

SELECT 
    'fo',
    fo_first_trade_month as first_trade_month,
    gender,
    age,
    state,
    kra_flag,
    tier,
    income_range,
    trade_cohort,
    amount_bucket,
    first_trade_value_bucket,
    intent_flag,
    active_sip_flag,
    mf_investor_flag,
    mf_aum,
    tier_flag,
    COUNT(DISTINCT user_id),
    COUNT(DISTINCT exch_order_no),
    SUM(traded_qty * avg_traded_price),
    SUM(brokerage)
FROM fo_final
GROUP BY 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16

UNION ALL

SELECT 
    'eq',
    eq_first_trade_month as first_trade_month,
    gender,
    age,
    state,
    kra_flag,
    tier,
    income_range,
    trade_cohort,
    amount_bucket,
    first_trade_value_bucket,
    intent_flag,
    active_sip_flag,
    mf_investor_flag,
    mf_aum,
    tier_flag,
    COUNT(DISTINCT user_id),
    COUNT(DISTINCT exch_order_no),
    SUM(traded_qty * avg_traded_price),
    SUM(brokerage)
FROM eq_final
GROUP BY 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16) t;

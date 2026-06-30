-- Redash query export
-- id: 22325
-- name: vishal bucket change check
-- created_at: 2026-05-08T15:15:53.757Z
-- updated_at: 2026-05-08T15:16:08.507Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH mtu_users AS (
    SELECT DISTINCT user_id
    FROM analytics_team.ever_traded_users_behavoiour4
    WHERE DATE_TRUNC('month', last_trade_date) = DATE_TRUNC('month', CURRENT_DATE)
),

trade_data AS (
    SELECT
        client_id::varchar AS user_id,
        good_till_days_date::date AS trade_date
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND good_till_days_date IS NOT NULL
),

base AS (
    SELECT
        m.user_id,

        -- latest trade till today snapshot (current_date -1)
        (
            SELECT MAX(t.trade_date)
            FROM trade_data t
            WHERE t.user_id = m.user_id
              AND t.trade_date <= CURRENT_DATE - 1
        ) AS today_last_trade,

        -- latest trade till yesterday snapshot (current_date -2)
        (
            SELECT MAX(t.trade_date)
            FROM trade_data t
            WHERE t.user_id = m.user_id
              AND t.trade_date <= CURRENT_DATE - 2
        ) AS yesterday_last_trade

    FROM mtu_users m
),

bucketed AS (
    SELECT
        user_id,
        CURRENT_DATE - 2 AS yesterday_date,
        CURRENT_DATE - 1 AS today_date,
        today_last_trade,
        yesterday_last_trade,

        CASE
            WHEN yesterday_last_trade IS NULL THEN '9. First Trade Ever'
            WHEN (CURRENT_DATE - 2) - yesterday_last_trade <= 7 THEN '1. <=7 days'
            WHEN (CURRENT_DATE - 2) - yesterday_last_trade BETWEEN 8 AND 15 THEN '2. 8-15 days'
            WHEN (CURRENT_DATE - 2) - yesterday_last_trade BETWEEN 16 AND 30 THEN '3. 16-30 days'
            WHEN (CURRENT_DATE - 2) - yesterday_last_trade BETWEEN 31 AND 60 THEN '4. 31-60 days'
            WHEN (CURRENT_DATE - 2) - yesterday_last_trade BETWEEN 61 AND 180 THEN '5. 61-180 days'
            WHEN (CURRENT_DATE - 2) - yesterday_last_trade BETWEEN 181 AND 360 THEN '6. 181-360 days'
            WHEN (CURRENT_DATE - 2) - yesterday_last_trade BETWEEN 361 AND 720 THEN '7. 361-720 days'
            ELSE '8. >720 days'
        END AS yesterday_bucket,

        CASE
            WHEN today_last_trade IS NULL THEN '9. First Trade Ever'
            WHEN (CURRENT_DATE - 1) - today_last_trade <= 7 THEN '1. <=7 days'
            WHEN (CURRENT_DATE - 1) - today_last_trade BETWEEN 8 AND 15 THEN '2. 8-15 days'
            WHEN (CURRENT_DATE - 1) - today_last_trade BETWEEN 16 AND 30 THEN '3. 16-30 days'
            WHEN (CURRENT_DATE - 1) - today_last_trade BETWEEN 31 AND 60 THEN '4. 31-60 days'
            WHEN (CURRENT_DATE - 1) - today_last_trade BETWEEN 61 AND 180 THEN '5. 61-180 days'
            WHEN (CURRENT_DATE - 1) - today_last_trade BETWEEN 181 AND 360 THEN '6. 181-360 days'
            WHEN (CURRENT_DATE - 1) - today_last_trade BETWEEN 361 AND 720 THEN '7. 361-720 days'
            ELSE '8. >720 days'
        END AS today_bucket

    FROM base
)

SELECT
    user_id,
    yesterday_date,
    yesterday_bucket,
    today_date,
    today_bucket,

    CASE
        WHEN yesterday_last_trade IS NULL 
             AND today_last_trade = CURRENT_DATE - 2
            THEN 'new_yesterday'

        WHEN yesterday_last_trade IS NULL 
             AND today_last_trade = CURRENT_DATE - 1
            THEN 'new_today'

        WHEN LEFT(yesterday_bucket,1)::int > LEFT(today_bucket,1)::int
            THEN 'positive'

        WHEN LEFT(yesterday_bucket,1)::int < LEFT(today_bucket,1)::int
            THEN 'negative'

        ELSE 'no_movement'
    END AS movement,

    CASE
        WHEN yesterday_last_trade IS NULL THEN NULL
        ELSE LEFT(today_bucket,1)::int - LEFT(yesterday_bucket,1)::int
    END AS bucket_change

FROM bucketed
ORDER BY user_id;

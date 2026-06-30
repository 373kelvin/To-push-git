-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-tbl_au_fno_kpi_daily
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-tbl_au_fno_kpi_daily
-- fetched_at: 2026-06-30 04:26:41
--
-- https://redash-mf.paytmmoney.com/queries/21936/source#24278   by PREM

-- drop table analytics_team.tbl_au_fno_kpi_daily;

-- CREATE TABLE analytics_team.tbl_au_fno_kpi_daily AS
-- (

truncate table analytics_team.tbl_au_fno_kpi_daily;

insert into analytics_team.tbl_au_fno_kpi_daily 

WITH base AS (
    SELECT *
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND segment = 'D'
),

first_trade_fo AS (
    SELECT user_id, first_trade_date::date AS dt
    FROM (
        SELECT 
            CAST(client_id AS VARCHAR) AS user_id,
            MIN(good_till_days_date) AS first_trade_date
        FROM base
        GROUP BY 1
    )
   -- WHERE first_trade_date::date >= current_date - 20
),

fo_ir AS (
    SELECT
        CAST(user_id AS VARCHAR) AS user_id,
        MIN(date(readiness_date)) AS fo_ir_ready_date
    FROM mf_paytmmoney.ir_users
    WHERE financial_product = 'EQUITY'
      AND sub_product = 'FO'
      AND readiness_date IS NOT NULL
    GROUP BY 1
),

fti AS (
    SELECT 
        user_id,
        instrument,
        custom_symbol,
        date(good_till_days_date) AS good_till_days_date,
        exchange_order_creation_time,
        REVERSE(SPLIT_PART(REVERSE(custom_symbol), ' ', 1)) AS cp,
        txn_type,
        order_type,
        traded_qty,
        avg_traded_price,
        date(expiry_date) AS expiry_date
    FROM (
        SELECT 
            CAST(client_id AS VARCHAR) AS user_id,
            instrument,
            custom_symbol,
            txn_type,
            order_type,
            traded_qty,
            avg_traded_price,
            good_till_days_date,
            exchange_order_creation_time,
            expiry_date,
            ROW_NUMBER() OVER (PARTITION BY client_id ORDER BY exchange_order_creation_time) AS rw
        FROM base
    )
    WHERE rw = 1
)

-- ✅ USER LEVEL TURNOVER (KEY FIX)
-- user_turnover AS (
--     SELECT 
--         a.dt,
--         a.user_id,
--         b.instrument,
--         SUM(b.traded_qty * b.avg_traded_price) AS user_turnover
--     FROM first_trade_fo a
--     LEFT JOIN fti b 
--         ON a.user_id = b.user_id
--     GROUP BY 1,2,3
-- )

    SELECT 
    a.dt,

    COUNT(DISTINCT a.user_id) AS fno_users,

    -- IR Buckets
    COUNT(DISTINCT CASE WHEN DATEDIFF(day, fo_ir_ready_date, a.dt) = 0 THEN a.user_id END) AS fno_0_day_IR,
    COUNT(DISTINCT CASE WHEN DATEDIFF(day, fo_ir_ready_date, a.dt) = 1 THEN a.user_id END) AS fno_1_day_IR,
    COUNT(DISTINCT CASE WHEN DATEDIFF(day, fo_ir_ready_date, a.dt) BETWEEN 2 AND 5 THEN a.user_id END) AS fno_2_5_day_IR,
    COUNT(DISTINCT CASE WHEN DATEDIFF(day, fo_ir_ready_date, a.dt) BETWEEN 6 AND 30 THEN a.user_id END) AS fno_6_30_day_IR,
    COUNT(DISTINCT CASE WHEN DATEDIFF(day, fo_ir_ready_date, a.dt) > 30 THEN a.user_id END) AS fno_30_plus_IR,

    -- -- Instrument split
    -- COUNT(CASE WHEN b.instrument = 'OPTIDX' THEN a.user_id END) AS FNO_Users_INDEX_OPTIONS,
    -- COUNT(CASE WHEN b.instrument = 'OPTSTK' THEN a.user_id END) AS fno_Users_Stock_options,
    -- COUNT(CASE WHEN b.instrument = 'FUTIDX' THEN a.user_id END) AS fno_Users_Index_Futures,
    -- COUNT(CASE WHEN b.instrument = 'FUTSTK' THEN a.user_id END) AS fno_Users_Stock_Futures,
    
    -- Instrument split
    COUNT(distinct CASE WHEN b.instrument = 'OPTIDX' THEN a.user_id END) AS FNO_Users_INDEX_OPTIONS,
    COUNT(distinct CASE WHEN b.instrument = 'OPTSTK' THEN a.user_id END) AS fno_Users_Stock_options,
    COUNT(distinct CASE WHEN b.instrument = 'FUTIDX' THEN a.user_id END) AS fno_Users_Index_Futures,
    COUNT(distinct CASE WHEN b.instrument = 'FUTSTK' THEN a.user_id END) AS fno_Users_Stock_Futures,

    -- Index classification
    COUNT(CASE WHEN custom_symbol LIKE 'SENSEX%' THEN a.user_id END) AS fno_Sensex,
    COUNT(CASE WHEN custom_symbol LIKE 'SENSEX50%' THEN a.user_id END) AS fno_Sensex50,
    COUNT(CASE WHEN custom_symbol LIKE 'BANKNIFTY%' THEN a.user_id END) AS fno_Banknifty,
    COUNT(CASE WHEN custom_symbol LIKE 'NIFTY%' THEN a.user_id END) AS fno_Nifty,
    COUNT(CASE WHEN custom_symbol LIKE 'FINNIFTY%' THEN a.user_id END) AS fno_Finnifty,
    COUNT(CASE WHEN custom_symbol LIKE 'MIDCPNIFTY%' THEN a.user_id END) AS fno_Midcpnifty,
    COUNT(CASE WHEN custom_symbol LIKE 'NIFTYNXT50%' THEN a.user_id END) AS fno_Niftynxt50,

    COUNT(CASE 
        WHEN custom_symbol NOT LIKE 'SENSEX%'
         AND custom_symbol NOT LIKE 'SENSEX50%'
         AND custom_symbol NOT LIKE 'BANKNIFTY%'
         AND custom_symbol NOT LIKE 'NIFTY%'
         AND custom_symbol NOT LIKE 'FINNIFTY%'
         AND custom_symbol NOT LIKE 'MIDCPNIFTY%'
         AND custom_symbol NOT LIKE 'NIFTYNXT50%'
        THEN a.user_id END) AS fno_Others,

    -- Buy/Sell
    COUNT(CASE WHEN txn_type = 'B' THEN a.user_id END) AS fno_Buy,
    COUNT(CASE WHEN txn_type = 'S' THEN a.user_id END) AS fno_Sell,

    -- CP split
    COUNT(CASE WHEN cp = 'PUT' THEN a.user_id END) AS fno_Put,
    COUNT(CASE WHEN cp = 'FUT' THEN a.user_id END) AS fno_Fut,
    COUNT(CASE WHEN cp = 'CALL' THEN a.user_id END) AS fno_Call,

    -- Expiry buckets (sample shown, same pattern continues)
    COUNT(CASE WHEN b.instrument = 'OPTIDX' AND expiry_date - good_till_days_date = 0 THEN a.user_id END) AS fno_Fno_Index_Options_O_day_expiry,
    COUNT(CASE WHEN b.instrument = 'OPTSTK' AND expiry_date - good_till_days_date = 0 THEN a.user_id END) AS fno_Fno_Stock_options_O_day_expiry,
    COUNT(CASE WHEN b.instrument = 'FUTIDX' AND expiry_date - good_till_days_date = 0 THEN a.user_id END) AS fno_Index_Futures_O_day_expiry,
    COUNT(CASE WHEN b.instrument = 'FUTSTK' AND expiry_date - good_till_days_date = 0 THEN a.user_id END) AS fno_Stock_Futures_O_day_expiry,
    
    -- 0 Day already done by you

-- 1–2 Days
COUNT(CASE WHEN b.instrument = 'OPTIDX' AND expiry_date - good_till_days_date BETWEEN 1 AND 2 THEN a.user_id END) AS "Fno_Index_Options_1_2_day_expiry",
COUNT(CASE WHEN b.instrument = 'OPTSTK' AND expiry_date - good_till_days_date BETWEEN 1 AND 2 THEN a.user_id END) AS "Fno_Stock_options_1_2_day_expiry",
COUNT(CASE WHEN b.instrument = 'FUTIDX' AND expiry_date - good_till_days_date BETWEEN 1 AND 2 THEN a.user_id END) AS "Index_Futures_1_2_day_expiry",
COUNT(CASE WHEN b.instrument = 'FUTSTK' AND expiry_date - good_till_days_date BETWEEN 1 AND 2 THEN a.user_id END) AS "Stock_Futures_1_2_day_expiry",

-- 3–7 Days
COUNT(CASE WHEN b.instrument = 'OPTIDX' AND expiry_date - good_till_days_date BETWEEN 3 AND 7 THEN a.user_id END) AS "Fno_Index_Options_3_7_day_expiry",
COUNT(CASE WHEN b.instrument = 'OPTSTK' AND expiry_date - good_till_days_date BETWEEN 3 AND 7 THEN a.user_id END) AS "Fno_Stock_options_3_7_day_expiry",
COUNT(CASE WHEN b.instrument = 'FUTIDX' AND expiry_date - good_till_days_date BETWEEN 3 AND 7 THEN a.user_id END) AS "Index_Futures_3_7_day_expiry",
COUNT(CASE WHEN b.instrument = 'FUTSTK' AND expiry_date - good_till_days_date BETWEEN 3 AND 7 THEN a.user_id END) AS "Stock_Futures_3_7_day_expiry",

-- 8–15 Days
COUNT(CASE WHEN b.instrument = 'OPTIDX' AND expiry_date - good_till_days_date BETWEEN 8 AND 15 THEN a.user_id END) AS "Fno_Index_Options_8_15_day_expiry",
COUNT(CASE WHEN b.instrument = 'OPTSTK' AND expiry_date - good_till_days_date BETWEEN 8 AND 15 THEN a.user_id END) AS "Fno_Stock_options_8_15_day_expiry",
COUNT(CASE WHEN b.instrument = 'FUTIDX' AND expiry_date - good_till_days_date BETWEEN 8 AND 15 THEN a.user_id END) AS "Index_Futures_8_15_day_expiry",
COUNT(CASE WHEN b.instrument = 'FUTSTK' AND expiry_date - good_till_days_date BETWEEN 8 AND 15 THEN a.user_id END) AS "Stock_Futures_8_15_day_expiry",

-- 15+ Days
COUNT(CASE WHEN b.instrument = 'OPTIDX' AND expiry_date - good_till_days_date > 15 THEN a.user_id END) AS "Fno_Index_Options_15_plus_day_expiry",
COUNT(CASE WHEN b.instrument = 'OPTSTK' AND expiry_date - good_till_days_date > 15 THEN a.user_id END) AS "Fno_Stock_options_15_plus_day_expiry",
COUNT(CASE WHEN b.instrument = 'FUTIDX' AND expiry_date - good_till_days_date > 15 THEN a.user_id END) AS "Index_Futures_15_plus_day_expiry",
COUNT(CASE WHEN b.instrument = 'FUTSTK' AND expiry_date - good_till_days_date > 15 THEN a.user_id END) AS "Stock_Futures_15_plus_day_expiry",

    -- Hourly
    COUNT(CASE WHEN DATE_PART(hour, exchange_order_creation_time) < 10 THEN a.user_id END) AS fno_Before_10_AM,
    COUNT(CASE WHEN DATE_PART(hour, exchange_order_creation_time) = 10 THEN a.user_id END) AS fno_10_11_AM,
    COUNT(CASE WHEN DATE_PART(hour, exchange_order_creation_time) = 11 THEN a.user_id END) AS fno_11_12_PM,
    COUNT(CASE WHEN DATE_PART(hour, exchange_order_creation_time) = 12 THEN a.user_id END) AS fno_12_1_PM,
    COUNT(CASE WHEN DATE_PART(hour, exchange_order_creation_time) = 13 THEN a.user_id END) AS fno_1_2_PM,
    COUNT(CASE WHEN DATE_PART(hour, exchange_order_creation_time) = 14 THEN a.user_id END) AS fno_2_3_PM,
    COUNT(CASE WHEN DATE_PART(hour, exchange_order_creation_time) >= 15 THEN a.user_id END) AS fno_After_3_PM,

    -- Order type
    COUNT(CASE WHEN order_type = 'LMT' THEN a.user_id END) AS fno_LMT,
    COUNT(CASE WHEN order_type = 'SL' THEN a.user_id END) AS fno_SL,
    COUNT(CASE WHEN order_type = 'SLM' THEN a.user_id END) AS fno_SLM,
    COUNT(CASE WHEN order_type = 'MKT' THEN a.user_id END) AS fno_MKT,

    -- Turnover (OLD - trade level)
    AVG(traded_qty * avg_traded_price) AS fno_turnover,
    AVG(CASE WHEN b.instrument = 'OPTIDX' THEN traded_qty * avg_traded_price END) AS fno_Fno_Index_Options_avg_turnover,
    AVG(CASE WHEN b.instrument = 'OPTSTK' THEN traded_qty * avg_traded_price END) AS fno_Fno_Stock_options_avg_turnover,
    AVG(CASE WHEN b.instrument = 'FUTIDX' THEN traded_qty * avg_traded_price END) AS fno_Index_Futures_avg_turnover,
    AVG(CASE WHEN b.instrument = 'FUTSTK' THEN traded_qty * avg_traded_price END) AS fno_Stock_Futures_avg_turnover

    -- -- ✅ NEW: USER LEVEL AVG (CORRECT METRIC)
    -- AVG(CASE WHEN ut.instrument = 'OPTIDX' THEN ut.user_turnover END) AS fno_index_options_avg_user_turnover,
    -- AVG(CASE WHEN ut.instrument = 'OPTSTK' THEN ut.user_turnover END) AS fno_stock_options_avg_user_turnover,
    -- AVG(CASE WHEN ut.instrument = 'FUTIDX' THEN ut.user_turnover END) AS fno_index_futures_avg_user_turnover,
    -- AVG(CASE WHEN ut.instrument = 'FUTSTK' THEN ut.user_turnover END) AS fno_stock_futures_avg_user_turnover

FROM first_trade_fo a
LEFT JOIN fo_ir c 
    ON a.user_id = c.user_id
LEFT JOIN fti b 
    ON a.user_id = b.user_id
-- LEFT JOIN user_turnover ut
--     ON a.user_id = ut.user_id 
--     AND a.dt = ut.dt

GROUP BY 1
ORDER BY 1 DESC;

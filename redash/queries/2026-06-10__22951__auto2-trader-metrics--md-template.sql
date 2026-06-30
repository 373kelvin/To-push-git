-- Redash query export
-- id: 22951
-- name: Auto2 :Trader Metrics- MD Template
-- created_at: 2026-06-09T18:49:56.490Z
-- updated_at: 2026-06-10T05:05:31.528Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- WITH params AS (
--     SELECT '2026-05-01'::date AS month_start
-- ),

-- REMEMBER IT HAS CURRENT MONTH -1M logic hence for current month June date will be as per MAY -- 

WITH params AS (
    SELECT DATE_TRUNC('month', CURRENT_DATE) - INTERVAL '1 month' AS month_start
),
derived AS (
    SELECT 
        month_start,
        DATEADD(month, 1, month_start)  AS month_end,
        DATEADD(month, -1, month_start) AS m1_start,
        TRIM(TO_CHAR(month_start, 'Month'))                       AS month_label,
        TO_CHAR(month_start, 'MM-YYYY')                           AS mm_yyyy,
        TO_CHAR(month_start, 'YYYY-MM')                           AS yyyy_mm,
        TO_CHAR(DATEADD(month,-1,month_start),'MM-YYYY')          AS m1_mm_yyyy,
        TO_CHAR(DATEADD(month,-2,month_start),'MM-YYYY')          AS m2_mm_yyyy,
        TO_CHAR(DATEADD(month,-3,month_start),'MM-YYYY')          AS m3_mm_yyyy
    FROM params
)

SELECT * FROM 
(
    SELECT  
        (SELECT month_label FROM derived) as month, 
        count(distinct client_id) as total_traders,
        count(distinct case when equity_ordering >= 1 then client_id else null end) as equity_ordering_traders,
        count(distinct case when fno_ordering >= 1 then client_id else null end) as fno_ordering_traders,
        count(distinct case when orders >= 500 and fno_ordering >= 1 then client_id else null end) as total_ultra_traders,
        count(distinct case when fno_ordering >= 1 and to_char(fod,'mm-yyyy') = (SELECT mm_yyyy FROM derived) then client_id else null end) as first_time_fno_traders,
        count(distinct case when fno_ordering >= 1 and to_char(lod,'mm-yyyy') = (SELECT m1_mm_yyyy FROM derived) then client_id else null end) as m1_fno_traders,
        count(distinct case when fno_ordering >= 1 and to_char(lod,'mm-yyyy') = (SELECT m2_mm_yyyy FROM derived) then client_id else null end) +
        count(distinct case when fno_ordering >= 1 and to_char(lod,'mm-yyyy') = (SELECT m3_mm_yyyy FROM derived) then client_id else null end) as M2_M3_fno_traders,
        sum(total_orders) as total_orders,
        sum(Eq_intra_day_orders) as Eq_intra_day_orders,
        sum(Eq_delivery_orders) as Eq_delivery_orders,
        sum(fno_orders) as fno_orders
    FROM (
        SELECT client_id,
            count(distinct exch_order_no) orders, 
            sum(distinct case when segment <> 'D' then 1 else 0 end) as equity_ordering,
            sum(distinct case when segment = 'D' then 1 else 0 end) as fno_ordering,
            count(distinct exch_order_no) as total_orders,
            count(distinct case when segment = 'D' then exch_order_no else null end) as fno_orders,
            count(distinct case when segment = 'E' and product in ('I','B','V') then exch_order_no else null end) as Eq_intra_day_orders,
            count(distinct case when segment = 'E' and product = 'C' then exch_order_no else null end) as Eq_delivery_orders
        FROM eq_summary.ORDER_SUMMARY
        WHERE traded_qty > 0
        AND status = 'Traded' 
        AND exch_order_no != 0 
        AND good_till_days_date::date >= (SELECT month_start FROM derived)
        AND good_till_days_date::date < (SELECT month_end FROM derived)
        GROUP BY 1
    ) a
    LEFT JOIN (
        SELECT client_id id, 
            min(good_till_days_date::date) as fod,
            max(case when good_till_days_date < (SELECT month_start FROM derived) then good_till_days_date::date else null end) as lod 
        FROM eq_summary.ORDER_SUMMARY 
        WHERE traded_qty > 0
        AND status = 'Traded' 
        AND segment = 'D'
        AND exch_order_no != 0 
        GROUP BY 1
    ) b ON b.id = a.client_id
) a
LEFT JOIN (
    SELECT (SELECT month_label FROM derived) as month, sum(brokerage) eq_Brokerage 
    FROM dbo.vw_cls_trade
    WHERE to_char(trade_time::date,'YYYY-MM') = (SELECT yyyy_mm FROM derived)
) b ON a.month = b.month
LEFT JOIN (
    SELECT (SELECT month_label FROM derived) as month, sum(brokerage) fno_Brokerage 
    FROM dbo.vw_cls_trade_fno
    WHERE to_char(trade_time::date,'YYYY-MM') = (SELECT yyyy_mm FROM derived)
) c ON a.month = c.month
LEFT JOIN (
    SELECT (SELECT month_label FROM derived) as month, 
        sum(case when type_ = 'FNO' then orders else null end) as FNO_zero_brokerage_orders,
        sum(case when type_ = 'Intraday' then orders else null end) as Intraday_zero_brokerage_orders,
        sum(case when type_ = 'delivery' then orders else null end) as delivery_zero_brokerage_orders,
        sum(case when type_ = 'FNO' then users else null end) as FNO_zero_brokerage_users,
        sum(case when type_ = 'Intraday' then users else null end) as Intraday_zero_brokerage_users,
        sum(case when type_ = 'delivery' then users else null end) as delivery_zero_brokerage_users
    FROM (
        SELECT case when series = 'EQ' and trddel_flag = 'DEL' then 'delivery' else 'Intraday' end as type_,
            count(distinct party_code) as users, 
            count(distinct order_no) as orders  
        FROM dbo.TBL_COMBINED_TRADE_DATA
        WHERE SAUDA_DATE >= (SELECT month_start FROM derived)
        AND SAUDA_DATE < (SELECT month_end FROM derived)
        AND PLAN_ID = 'D00-I00-F00'
        GROUP BY 1
        UNION ALL 
        SELECT 'FNO' as type_,
            count(distinct party_code) as users, 
            count(distinct order_no) as orders  
        FROM dbo.TBL_COMBINED_TRADE_DATA_FNO
        WHERE SAUDA_DATE >= (SELECT month_start FROM derived)
        AND SAUDA_DATE < (SELECT month_end FROM derived)
        AND PLAN_ID = 'D00-I00-F00'
        GROUP BY 1
    ) ab
) d ON a.month = d.month

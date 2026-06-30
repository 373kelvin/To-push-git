-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics-prod-bi-amo_pending_dod
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics-prod-bi-amo_pending_dod
-- fetched_at: 2026-06-30 04:51:01
--
truncate table analytics_team.amo_pending_dod;
insert into analytics_team.amo_pending_dod
WITH eq_amo AS (
    SELECT 
        'eq' AS trade_type,
        a.eq_client_id AS user_id,
        a.eq_order_no AS order_no,
        a.eq_internal_entry_date AS entry_time,
        a.symbol,
        a.custom_symbol,
        a.good_till_date,
        b.eq_reason_description AS error_reason,
        b.eq_ord_status AS status 
    FROM (
        SELECT eq_client_id, eq_order_no, eq_internal_entry_date,eq_custom_symbol as custom_symbol ,date(eq_good_till_date) as good_till_date, eq_symbol as symbol
        FROM eq_mo_oms.eq_orders
        WHERE eq_order_gen_type = 'AMO'
        AND eq_order_type not in (3,4)
    ) AS a
    LEFT JOIN (
        SELECT eq_order_no, eq_ord_status, eq_reason_description
        FROM (
            SELECT eq_order_no, eq_ord_status, eq_reason_description,
                   ROW_NUMBER() OVER (PARTITION BY eq_order_no ORDER BY eq_serial_no DESC) AS rnk 
            FROM eq_mo_oms.eq_orders
        ) t
        WHERE rnk = 1
    ) AS b 
    ON a.eq_order_no = b.eq_order_no
),

drv AS (
    SELECT 
        'drv' AS trade_type,
        a.drv_client_id AS user_id,
        a.drv_order_no AS order_no,
        a.drv_internal_entry_date AS entry_time,
        a.symbol,
        a.custom_symbol,
a.good_till_date,
        b.drv_reason_description AS error_reason,
        b.drv_status AS status 
    FROM (
        SELECT drv_client_id, drv_order_no, drv_internal_entry_date,drv_custom_symbol as custom_symbol ,date(drv_good_till_date) as good_till_date, drv_symbol as symbol
        FROM eq_mo_oms.drv_orders
        WHERE drv_order_gen_type='AMO'
        AND drv_order_type not in (3,4)
    ) AS a
    LEFT JOIN (
        SELECT drv_order_no, drv_status, drv_reason_description
        FROM (
            SELECT drv_order_no, drv_status, drv_reason_description,
                   ROW_NUMBER() OVER (PARTITION BY drv_order_no ORDER BY drv_serial_no DESC) AS rnk 
            FROM eq_mo_oms.drv_orders
        ) t
        WHERE rnk = 1
    ) AS b 
    ON a.drv_order_no = b.drv_order_no
),

--inal Select with explicit columns
final as  (SELECT 
    trade_type,
    user_id,
    order_no,
    symbol,
    custom_symbol,
    good_till_date,
    entry_time,
    error_reason,
    status
FROM eq_amo
UNION ALL
SELECT 
    trade_type,
    user_id,
    order_no,
    symbol,
    custom_symbol,
    good_till_date,
    entry_time,
    error_reason,
    status
FROM drv),

ranked_clients AS (
    SELECT
        user_id,
        CASE
            WHEN SUM(CASE WHEN status = 'T' THEN 1 ELSE 0 END) > 0 THEN 'T'
            WHEN SUM(CASE WHEN status = 'R' THEN 1 ELSE 0 END) > 0 THEN 'R'
            WHEN SUM(CASE WHEN status = 'D' THEN 1 ELSE 0 END) > 0 THEN 'D'
            WHEN SUM(CASE WHEN status = 'C' THEN 1 ELSE 0 END) > 0 THEN 'C'
        END AS final_status
    FROM (
        SELECT DISTINCT 
            user_id, 
            order_no, 
            status
        FROM final
     
        where entry_time > (CURRENT_DATE - INTERVAL '1 day') + INTERVAL '15:30:30'
        AND entry_time <  (CURRENT_DATE) + INTERVAL '09:15:00'
    ) AS filtered_orders
    GROUP BY user_id
),

base as (select trade_type,
    a.user_id,
    order_no,
    symbol,
    custom_symbol,
    good_till_date,
    entry_time,
    error_reason,
    status,b.final_status,
    rank() over(partition by a.user_id order by  order_no, entry_time desc) rnk   from final as a left join ranked_clients as b on a.user_id = b.user_id) 


SELECT distinct a.user_id,
    trade_type,
    enc_first_name, 
    enc_last_name,
    custom_symbol as stock_name,
    good_till_date::date,
    entry_time::date,
    CASE
    WHEN EXTRACT(DOW FROM good_till_date::date) = 1 THEN
        (good_till_date::date - INTERVAL '3 day')::date
    ELSE
        (good_till_date::date - INTERVAL '1 day')::date
END AS entry_date
FROM base a left join (select user_id, enc_first_name, enc_last_name from mf_kyc.kyc_user_details) as b on a.user_id = b.user_id
where final_status = 'C' and rnk = 1

-- Redash query export
-- id: 21778
-- name: New Query
-- created_at: 2026-04-06T05:38:57.991Z
-- updated_at: 2026-04-06T05:38:57.991Z
-- tags: (none)
-- categories: payments
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
--CREATE OR REPLACE VIEW analytics_team.prt_order_sum_sip AS

--select count(*) from 
(SELECT 
    a.sip_inst_date,
    b.order_id,
    a.sip_id,
    a.paytm_scrip_id,
    a.security_id,
    a.frequency,
    a.sip_day,
    a.sip_date,
    a.invest_type,
    a.sip_inst_status,
    a.sip_inst_qty,
    a.sip_inst_amt,
    a.client_id,
    a.sip_type,
    a.api_ver,
    c.reason_description,
    b.failure_reason,
    b.order_creation_status,
    b.is_first_order,
    b.transaction_id,
    f.fms_status,
    f.fms_error_code,
    c.traded_qty,
    c.avg_traded_price,
    c.custom_symbol,
    c.order_date,
    c.order_status,
    sm.SM_EXCH_INSTRUMENT_TYPE AS product_type
FROM
(
    SELECT 
        created_at          AS sip_inst_date,
        sip_id,
        paytm_scrip_id,
        security_id,
        frequency,
        sip_day,
        sip_date,
        invest_type,
        status              AS sip_inst_status,
        qty                 AS sip_inst_qty,
        amount              AS sip_inst_amt,
        client_id::VARCHAR,
        sip_type,
        api_ver
    FROM eq_fo.sip_instruction
) a

LEFT JOIN eq_fo.sip_order b
    ON a.sip_id = b.sip_id


LEFT JOIN (
    SELECT *
    FROM (
        SELECT
            customer_id,
            created_at,
            approved_amount,
            fms_status,
            fms_error_code,
            ROW_NUMBER() OVER (
                PARTITION BY customer_id, DATE(created_at)
                ORDER BY created_at DESC
            ) AS rn
        FROM eq_fms.fms_txn
        --WHERE fms_status = 'S'
    ) t
    WHERE rn = 1
) f
ON a.client_id = f.customer_id
 AND DATE(f.created_at) = DATE(b.created_at)
--AND ABS(f.approved_amount - a.sip_inst_amt) < 1

LEFT JOIN eq_mo_oms.SECURITY_MASTER sm
ON sm.SM_SCRIP_CODE = a.security_id

LEFT JOIN
(
    SELECT 
        traded_qty::INT                         AS traded_qty,
        order_no::VARCHAR                       AS order_no,
        avg_traded_price::FLOAT                 AS avg_traded_price,
        custom_symbol::VARCHAR                  AS custom_symbol,
        DATE(good_till_days_date)               AS order_date,
        status::VARCHAR                         AS order_status,
        exch_instrument_type::VARCHAR           AS product_type,
        reason_description::VARCHAR             AS reason_description
    FROM eq_summary.order_summary
    WHERE platform_name = 'system-sip'

    UNION ALL

    SELECT 
        eq_total_traded_qty::INT                AS traded_qty,
        eq_order_no::VARCHAR                    AS order_no,
        eq_avg_price::FLOAT                     AS avg_traded_price,
        eq_custom_symbol::VARCHAR               AS custom_symbol,
        DATE(eq_good_till_date)                 AS order_date,
        eq_ord_status::VARCHAR                  AS order_status,
        eq_exch_instrument_type::VARCHAR        AS product_type,
        NULL                                    AS reason_description 
    FROM eq_mo_oms.eq_orders
    WHERE eq_remarks1 = 'system-sip'
      AND DATE(eq_good_till_date) = CURRENT_DATE
) c
    ON b.order_id = c.order_no
    
order by 1 desc 
limit 10
)

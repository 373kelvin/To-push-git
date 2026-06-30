-- Redash query export
-- id: 21410
-- name: order_summary_sip ( better )
-- created_at: 2026-03-14T14:58:55.590Z
-- updated_at: 2026-03-18T07:56:33.573Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
CREATE OR REPLACE  VIEW drop analytics_team.prt_order_sum_sip AS
-- SELECT COUNT(*) 
-- from ( 
SELECT 
    a.sip_inst_date,
    a.order_id , 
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
    c.traded_qty,
    c.avg_traded_price,
    c.custom_symbol,
    c.order_date,
    c.order_status,
    c.product_type

FROM
(
    SELECT 
        created_at AS sip_inst_date,
        sip_id,
        paytm_scrip_id,
        security_id,
        frequency,
        sip_day,
        sip_date,
        invest_type,
        status AS sip_inst_status,
        qty AS sip_inst_qty,
        amount AS sip_inst_amt,
        client_id::VARCHAR
    FROM eq_fo.sip_instruction
) a

LEFT JOIN eq_fo.sip_order b
    ON a.sip_id = b.sip_id

LEFT JOIN
(
    SELECT 
        traded_qty::INT,
        order_no::VARCHAR,
        avg_traded_price::FLOAT,
        custom_symbol::VARCHAR,
        DATE(good_till_days_date) AS order_date,
        status::VARCHAR AS order_status,
        exch_instrument_type::VARCHAR AS product_type
    FROM eq_summary.order_summary
    WHERE platform_name = 'system-sip'

    UNION ALL

    SELECT 
        eq_total_traded_qty::INT,
        eq_order_no::VARCHAR,
        eq_avg_price::FLOAT,
        eq_custom_symbol::VARCHAR,
        DATE(eq_good_till_date) AS order_date,
        eq_ord_status::VARCHAR AS order_status,
        eq_exch_instrument_type::VARCHAR AS product_type
    FROM eq_mo_oms.eq_orders
    WHERE eq_remarks1 = 'system-sip'
      AND DATE(eq_good_till_date) = CURRENT_DATE
) c
ON b.order_id = c.order_no
--)

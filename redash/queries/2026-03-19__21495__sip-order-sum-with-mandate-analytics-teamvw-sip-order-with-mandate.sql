-- Redash query export
-- id: 21495
-- name: SIP order sum with mandate analytics_team.vw_sip_order_with_mandate
-- created_at: 2026-03-18T12:01:45.596Z
-- updated_at: 2026-03-19T04:44:52.542Z
-- tags: (none)
-- categories: mf, payments
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
--CREATE OR REPLACE VIEW  analytics_team.vw_sip_order_with_mandate AS
SELECT 
    o.*,
    CASE 
        WHEN m.user_id IS NOT NULL THEN 'YES'
        ELSE 'NO'
    END AS mandate_success,
    m.mandate_start_date,
    m.deleted_on,
    m.paused_on
FROM analytics_team.prt_order_sum_sip o
LEFT JOIN (
    SELECT 
        user_id,
        mandate_start_date,
        COALESCE(JSON_EXTRACT_PATH_TEXT(meta_data, 'deletedOn')::date, '2099-12-31'::date) AS deleted_on,
        COALESCE(JSON_EXTRACT_PATH_TEXT(meta_data, 'pausedOn')::date, '2099-12-31'::date) AS paused_on
    FROM pm_mandates.mandate_entity
    WHERE client_origin = 22
    and ( status = 'SUCCESS' or ( state = 'mandate_failed' 
     and (JSON_EXTRACT_PATH_TEXT(meta_data, 'deletedOn') is not null or JSON_EXTRACT_PATH_TEXT(meta_data, 'pausedOn' ) is not null) ))
) m 
    ON o.client_id = m.user_id
    AND m.mandate_start_date <= o.order_date
    AND m.deleted_on >= o.order_date
    AND m.paused_on >= o.order_date;

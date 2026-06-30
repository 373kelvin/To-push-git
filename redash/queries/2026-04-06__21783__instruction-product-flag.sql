-- Redash query export
-- id: 21783
-- name: instruction product flag
-- created_at: 2026-04-06T10:22:22.346Z
-- updated_at: 2026-04-06T10:22:22.346Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
    a.*,
    s.SM_EXCH_INSTRUMENT_TYPE AS product_type
    

FROM eq_fo.sip_instruction a

LEFT JOIN eq_mo_oms.security_master s
    ON a.security_id = s.SM_SCRIP_CODE
--where SM_EXCH_INSTRUMENT_TYPE is not null
--limit 100

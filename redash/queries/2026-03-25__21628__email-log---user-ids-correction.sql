-- Redash query export
-- id: 21628
-- name: Email Log - user ids (correction)
-- created_at: 2026-03-25T11:49:06.943Z
-- updated_at: 2026-03-25T11:49:06.943Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select a.user_id as user_id, enc_email as identifier, a.time_stamp_created as created_at, a.time_stamp_updated as updated_at,CASE
           WHEN verification_source = 0 THEN 'CRM'
           WHEN verification_source = 1 THEN 'OCR'
           WHEN verification_source = 2 THEN 'CVL'
           WHEN verification_source = 3 THEN 'AI_VISION'
           WHEN verification_source = 4 THEN 'DIGILOCKER'
           WHEN verification_source = 5 THEN 'USER_PROFILE_VERIFIED'
           WHEN verification_source = 6 THEN 'KYC_VERIFIED'
           WHEN verification_source = 7 THEN 'IPV'
           WHEN verification_source = 8 THEN 'KRA_DOWNLOAD'
           WHEN verification_source = 9 THEN 'HYPER_VERGE'
           WHEN verification_source = 10 THEN 'OAUTH'
           WHEN verification_source = 11 THEN 'GOOGLE_OAUTH'
           ELSE NULL
       END AS verification_source, CASE
           WHEN field_status_agent = 0 THEN 'OPEN'
           WHEN field_status_agent = 6 THEN 'UPLOADED'
           WHEN field_status_agent = 4 THEN 'SUBMITTED'
           WHEN field_status_agent = 1 THEN 'ASSIGNED'
           WHEN field_status_agent = 2 THEN 'ACCEPTED'
           WHEN field_status_agent = 3 THEN 'REJECTED'
           WHEN field_status_agent = 5 THEN 'CLOSED'
           ELSE NULL
       END AS field_status_agent
from mf_kyc.kyc_field_validation a 
join mf_kyc.kyc_user_details b on a.user_id =b.user_id 
where a.user_id in (1754917380) and a.field_name in (1);

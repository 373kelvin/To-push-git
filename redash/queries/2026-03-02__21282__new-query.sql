-- Redash query export
-- id: 21282
-- name: New Query
-- created_at: 2026-03-02T13:30:32.062Z
-- updated_at: 2026-03-02T16:29:04.187Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 18
select
    user_id,
    request_id,

    date(min(created_at)) as initiation_date,

    date(min(case when status = 'CMR_VERIFICATION_IN_PROGRESS' 
        then updated_at end)) as cmr_submitted_date,

    date(min(case when status = 'CMR_VERIFIED' 
        then updated_at end)) as cmr_verified_date,

    date(min(case when status = 'CMR_REJECTED' 
        then updated_at end)) as cmr_rejected_date,

    date(min(case when status = 'ESIGN_SUBMITTED' 
        then updated_at end)) as esign_submitted_date,

    date(min(case when status = 'ASSIGNED_TO_CS' 
        then updated_at end)) as assigned_to_cs_date,

    date(min(case when status = 'ASSIGNED_TO_OPS' 
        then updated_at end)) as assigned_to_ops_date,

    date(min(case when status = 'RETAINED' 
        then updated_at end)) as retained_date,
        
    date(min(case when status = 'CLOSED' 
        then updated_at end)) as closed_date

from mf_paytmmoney.product_deactivation_crm_request_aud
where created_at >= '2025-03-01'
  

group by user_id, request_id
order by initiation_date
limit 1000;

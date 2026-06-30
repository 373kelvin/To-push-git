-- Redash query export
-- id: 21047
-- name: Mandate Analysis MOM
-- created_at: 2026-02-11T13:00:12.737Z
-- updated_at: 2026-02-13T10:33:07.788Z
-- tags: (none)
-- categories: payments
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select to_char(mandate_registration_date, 'yyyy-mm') as months,
mandate_sub_type ,ISSUE, 

(case when state = 'mandate_success' then 'SUCCESS'
      when state = 'mandate_cancelled' then 'USER_CANCELED'
      when state = 'mandate_failed' then 'FAILED'
      else 'Others' 
      end
) as status , count ( distinct mandate_id) as total_mandate,

 count (distinct case when (state ='mandate_cancelled' or (state = 'mandate_failed' and remarks = 'SUCCESS') )and datediff('month',mandate_registration_date , updated_at) <= 3 then mandate_id end) as cancelled_within_3_months,
 count (distinct case when (state ='mandate_cancelled' or (state = 'mandate_failed' and remarks = 'SUCCESS') ) and datediff('month',mandate_registration_date , updated_at) > 3 then mandate_id end)as cancelled_post_3_months,
 sum(case when  state ='mandate_cancelled' then canceled_SIPs end ) as cancelled_SIPs
 



 
 
from (
select mandate_id , mandate_registration_date , a.updated_at  , state, mandate_sub_type, remarks,


case 
    when remarks like 'PG Remark: null, AUTO FAILURE - Mandate was in pending even after cutoff%' 
        or remarks = 'auto-failed' 
        then 'AUTO FAILURE'
                
    when remarks like 'PORTED SCAN MANDATE%' 
         then 'PORTED SCAN MANDATE'
                
    when remarks like 'Account%' 
        then 'Registration Failure'
                
    when lower(remarks) like '%bank%' 
        then 'Bank Related Failure'
                
    when lower(remarks) like '%upi%' 
        then 'UPI Related Failure'
                
    when lower(remarks) like '%you%' 
        then 'User Failure'
                
    else 'Others'
    end as ISSUE,



count(distinct case when b.status != 'ACTIVE' then b.id end ) as canceled_SIPs

from pm_mandates.mandate_entity a
left join mf_transaction.mf_user_sip b
on a.mandate_id = b.selected_mandate_id
where client_origin in (20,28) 
--where mandate_registration_date  between '2025-08-01 00:00:00' and '2025-08-31 23:59:59'
group by 1,2,3,4,5,6,7


) 

group by 1,2,3,4
order by 1 desc ,2,3,4

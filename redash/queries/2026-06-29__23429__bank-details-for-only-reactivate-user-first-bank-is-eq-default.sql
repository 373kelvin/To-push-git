-- Redash query export
-- id: 23429
-- name: Bank details for only reactivate user, first bank is eq default
-- created_at: 2026-06-29T07:59:38.284Z
-- updated_at: 2026-06-29T08:00:42.856Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- parameters: From Date, To Date
with base as (

select    a.user_id
from    ( select distinct user_id
          from   mf_paytmmoney.bo_request_queue
          where  request_type = 'REACTIVATE'
          and    status      IN (1, 2, 3, 4, 5)
          and    updated_at::date >= '{{From Date}}'
          and    updated_at::date <= '{{To Date}}'       ) as a
                                                           inner join
        ( select distinct user_id
          from   bo_user.segment
          where  nse_resp_rcvd_at::date >= '{{From Date}}'
          and    nse_resp_rcvd_at::date <= '{{To Date}}'
          and    nse_status = 1                           ) as b
                                                            on a.user_id = b.user_id 
),

cte as (
select    a.*, enc_bank_account_number, enc_ifsc_code, enc_bank_name, is_equity_default
from     (select user_id, equity_ucc
          from   mf_paytmmoney.user_onboarding_details
          where  user_id in (select user_id from base)
         ) as a
           left join
         ( select user_id, enc_bank_account_number, enc_ifsc_code, enc_bank_name, is_equity_default
           from   mf_paytmmoney.bank_account_info
           where  verification_status  = 'VERIFIED'
           and    is_equity_active     =  3
           and    user_id in (select user_id from base)
         ) as b
           on a.user_id = b.user_id
),

cte1 as (
select *, 1 as rn
from   cte
where  is_equity_default = 1
union all
select *, row_number() over (partition by user_id order by enc_bank_name) + 1 as rn
from   cte
where  is_equity_default <> 1
),

cte2 as (
select equity_ucc, user_id,
       case when rn = 1 then enc_bank_name end as _1_b_name,
       case when rn = 1 then enc_ifsc_code end as _1_ifsc,
       case when rn = 1 then enc_bank_account_number end as _1_bank_acc,

       case when rn = 2 then enc_bank_name end as _2_b_name,
       case when rn = 2 then enc_ifsc_code end as _2_ifsc,
       case when rn = 2 then enc_bank_account_number end as _2_bank_acc,

       case when rn = 3 then enc_bank_name end as _3_b_name,
       case when rn = 3 then enc_ifsc_code end as _3_ifsc,
       case when rn = 3 then enc_bank_account_number end as _3_bank_acc,

       case when rn = 4 then enc_bank_name end as _4_b_name,
       case when rn = 4 then enc_ifsc_code end as _4_ifsc,
       case when rn = 4 then enc_bank_account_number end as _4_bank_acc,
    
       case when rn = 5 then enc_bank_name end as _5_b_name,
       case when rn = 5 then enc_ifsc_code end as _5_ifsc,
       case when rn = 5 then enc_bank_account_number end as _5_bank_acc
from cte1
)

select a.*
     , case when b.user_id is not null then 'Y' else 'N' end as flag_nomination
     , enc_equity_bo_id as "mf_paytmmoney.bo_id"
    --  , row_number() over (order by a.equity_ucc) as rn
from   (
  select   equity_ucc, user_id
         , max(_1_b_name  ) as "mf_paytmmoney.1_b_name"
         , max(_1_ifsc    ) as "mf_paytmmoney.1_ifsc"
         , max(_1_bank_acc) as "mf_paytmmoney.1_bank_acc"
         , max(_2_b_name  ) as "mf_paytmmoney.2_b_name"
         , max(_2_ifsc    ) as "mf_paytmmoney.2_ifsc"
         , max(_2_bank_acc) as "mf_paytmmoney.2_bank_acc"
         , max(_3_b_name  ) as "mf_paytmmoney.3_b_name"
         , max(_3_ifsc    ) as "mf_paytmmoney.3_ifsc"
         , max(_3_bank_acc) as "mf_paytmmoney.3_bank_acc"
         , max(_4_b_name  ) as "mf_paytmmoney.4_b_name"
         , max(_4_ifsc    ) as "mf_paytmmoney.4_ifsc"
         , max(_4_bank_acc) as "mf_paytmmoney.4_bank_acc"
         , max(_5_b_name  ) as "mf_paytmmoney.5_b_name"
         , max(_5_ifsc    ) as "mf_paytmmoney.5_ifsc"
         , max(_5_bank_acc) as "mf_paytmmoney.5_bank_acc"
  from     cte2
  group by 1, 2                                ) as a
                                                 left join
( select distinct user_id
  from   mf_kyc.onboarding_nominee
  where  product   = 'EQ'
  and    is_active =  1                        ) as b
                                                 on a.user_id = b.user_id
                                                 left join
( select distinct user_id, enc_equity_bo_id
  from   mf_paytmmoney.user_onboarding_details ) as c
                                                 on a.user_id = c.user_id
-- qualify rn <= 400000
-- qualify rn >  400000

-- Redash query export
-- id: 23410
-- name: LK1 view work flow ( dt.27 jun ) created by PRT
-- created_at: 2026-06-26T13:06:54.115Z
-- updated_at: 2026-06-26T19:45:10.929Z
-- tags: (none)
-- categories: funnel, lk1_ob_data_prep
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- -----------------------------------------------------------------------------
-- STEP 1 — Drop staging table
-- -----------------------------------------------------------------------------
BEGIN;
  DROP TABLE IF EXISTS analytics_team.vw_ob_funnel_data_workflow_pratham_2509_testing_stg;
COMMIT;


-- -----------------------------------------------------------------------------
-- STEP 2 — Recreate staging table (same DDL as prod)
-- -----------------------------------------------------------------------------
BEGIN;
  CREATE TABLE analytics_team.vw_ob_funnel_data_workflow_pratham_2509_testing_stg (
    LIKE analytics_team.vw_ob_funnel_data_workflow_pratham_2509_testing
  );
COMMIT;


-- -----------------------------------------------------------------------------
-- STEP 3 — Load staging (paste Pratham 2509 funnel query below)
-- -----------------------------------------------------------------------------
BEGIN;
  INSERT INTO analytics_team.vw_ob_funnel_data_workflow_pratham_2509_testing_stg
  (

with cte_ob_data_prep as 
(
select a.*
     , case 
    when readiness_date is null and fo_segment_select_dt is null then 'OTHERS'
    when readiness_date is not null and fo_segment_select_dt is null then 'OTHERS'
    when readiness_date is null and fo_segment_select_dt is not null then 'OTHERS'
    when fo_segment_select_dt >= readiness_date then 'POST IR'
    when fo_segment_select_dt < readiness_date then 'PRE IR'
    else 'UNKNOWN'
  end as fo_prepost_flag
  
     , case when b.user_id is not null then 'Existing to KRA' else 'New to KRA' end as flag_kra
     , case when c.user_id is not null then 1 else 0 end as flag_intent
from   analytics_team.ob_data_prep_temp_with_workflow_lk1 as a
                                                      left join
      (select distinct user_id
       from   mf_kyc.cvl_data_log
       where  log_type = 'DATA_DOWNLOAD'
       and    cvl_actual_status like '%KN'          ) as b
                                                      on a.user_id = b.user_id
                                                      left join
      (select distinct cast(user_id as varchar) as user_id
       from   mf_paytmmoney.user_onboarding_workflow_mapping
       where  intent = 1                                     ) as c
                                                               on a.user_id = c.user_id
),

cte_open as
(
select   base.signup_date as dated, base.ob_source as channel, base.signup_platform, base.journey, base.flag_kra, base.workflow_type, base.flag_intent
       , base.fo_prepost_flag
       , a.cnt as signups
       , b.cnt as optins
       , c.cnt as plan_selected
       , p.cnt as pan_created
       , q.cnt as aadhar_validated
       , j.cnt as pan_uploads
       , k.cnt as photo_submitted
       , l.cnt as sign_submitted
       , d.cnt as bank_add_request
       , e.cnt as tnc_accepted
       , f.cnt as segment_selected
       , g.cnt as add_per_details
       , r.cnt as all_docs_submitted
       , s.cnt as all_docs_verified
       , h.cnt as aof_verified
       , i.cnt as esigns
       , t.cnt as ir
       , u.cnt as funds_added
       , m.cnt as first_trade_done
       , n.cnt as eq_first_trade_done
       , o.cnt as fo_first_trade_done
       , o2.cnt as fo_segment_selected_done
       , o3.cnt as fo_ir_done
       , o4.cnt as mtf_segment_selected_done
       , o5.cnt as mtf_ir_done
       , o6.cnt as mtf_first_trade_done
       , v.cnt as first_mf_transaction_done
       , w.cnt as email_kyc_done
       , x.cnt as mobile_kyc_done
       , y.cnt as nominee_submitted_done
       , z.cnt as first_sip_done
       , za.cnt as first_lumpsum_done
       , zb.cnt as app_install_done
       , zc.cnt as churn_by_fund
       , zd.cnt as fno_proof_submit_done
       , ze.cnt as etf_sip_new_users_total
       , zf.cnt as etf_sip_new_users_mf
       , zg.cnt as any_product_first_trade_done
       
from    (select   signup_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag
         from    (select   distinct ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag
                  from     cte_ob_data_prep) as a 
                                             cross join
                 (select   distinct signup_date
                  from     cte_ob_data_prep
                  where    signup_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) )
        ) as base
          left join
        ( select   signup_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    signup_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as a on base.signup_date = a.signup_date and base.journey = a.journey and base.signup_platform = a.signup_platform and base.ob_source = a.ob_source and base.flag_kra = a.flag_kra and base.workflow_type = a.workflow_type and base.flag_intent = a.flag_intent and base.fo_prepost_flag = a.fo_prepost_flag
          left join
        ( select   optin_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    optin_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as b on base.signup_date = b.optin_dt and base.journey = b.journey and base.signup_platform = b.signup_platform and base.ob_source = b.ob_source and base.flag_kra = b.flag_kra and base.workflow_type = b.workflow_type and base.flag_intent = b.flag_intent and base.fo_prepost_flag = b.fo_prepost_flag
          left join
        ( select   plan_selected_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    plan_selected_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as c on base.signup_date = c.plan_selected_dt and base.journey = c.journey and base.signup_platform = c.signup_platform and base.ob_source = c.ob_source and base.flag_kra = c.flag_kra and base.workflow_type = c.workflow_type and base.flag_intent = c.flag_intent and base.fo_prepost_flag = c.fo_prepost_flag
          left join
        ( select   bank_add_request_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    bank_add_request_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as d on base.signup_date = d.bank_add_request_dt and base.journey = d.journey and base.signup_platform = d.signup_platform and base.ob_source = d.ob_source and base.flag_kra = d.flag_kra and base.workflow_type = d.workflow_type and base.flag_intent = d.flag_intent and base.fo_prepost_flag = d.fo_prepost_flag
          left join
        ( select   tnc_accepted_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    tnc_accepted_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as e on base.signup_date = e.tnc_accepted_dt and base.journey = e.journey and base.signup_platform = e.signup_platform and base.ob_source = e.ob_source and base.flag_kra = e.flag_kra and base.workflow_type = e.workflow_type and base.flag_intent = e.flag_intent and base.fo_prepost_flag = e.fo_prepost_flag
          left join
        ( select   segment_select_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    segment_select_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as f on base.signup_date = f.segment_select_dt and base.journey = f.journey and base.signup_platform = f.signup_platform and base.ob_source = f.ob_source and base.flag_kra = f.flag_kra and base.workflow_type = f.workflow_type and base.flag_intent = f.flag_intent and base.fo_prepost_flag = f.fo_prepost_flag
          left join
        ( select   add_per_details_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    add_per_details_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as g on base.signup_date = g.add_per_details_dt and base.journey = g.journey and base.signup_platform = g.signup_platform and base.ob_source = g.ob_source and base.flag_kra = g.flag_kra and base.workflow_type = g.workflow_type and base.flag_intent = g.flag_intent and base.fo_prepost_flag = g.fo_prepost_flag
          left join
        ( select   aof_verified_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    aof_verified_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as h on base.signup_date = h.aof_verified_dt and base.journey = h.journey and base.signup_platform = h.signup_platform and base.ob_source = h.ob_source and base.flag_kra = h.flag_kra and base.workflow_type = h.workflow_type and base.flag_intent = h.flag_intent and base.fo_prepost_flag = h.fo_prepost_flag
          left join
        ( select   esign_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    esign_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as i on base.signup_date = i.esign_dt and base.journey = i.journey and base.signup_platform = i.signup_platform and base.ob_source = i.ob_source and base.flag_kra = i.flag_kra and base.workflow_type = i.workflow_type and base.flag_intent = i.flag_intent and base.fo_prepost_flag = i.fo_prepost_flag
          left join
        ( select   pan_uploads_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    pan_uploads_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as j on base.signup_date = j.pan_uploads_dt and base.journey = j.journey and base.signup_platform = j.signup_platform and base.ob_source = j.ob_source and base.flag_kra = j.flag_kra and base.workflow_type = j.workflow_type and base.flag_intent = j.flag_intent and base.fo_prepost_flag = j.fo_prepost_flag
          left join
        ( select   photo_submitted_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    photo_submitted_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as k on base.signup_date = k.photo_submitted_dt and base.journey = k.journey and base.signup_platform = k.signup_platform and base.ob_source = k.ob_source and base.flag_kra = k.flag_kra and base.workflow_type = k.workflow_type and base.flag_intent = k.flag_intent and base.fo_prepost_flag = k.fo_prepost_flag
          left join
        ( select   sign_submitted_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    sign_submitted_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as l on base.signup_date = l.sign_submitted_dt and base.journey = l.journey and base.signup_platform = l.signup_platform and base.ob_source = l.ob_source and base.flag_kra = l.flag_kra and base.workflow_type = l.workflow_type and base.flag_intent = l.flag_intent and base.fo_prepost_flag = l.fo_prepost_flag
          left join
        ( select   first_trade_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    first_trade_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as m on base.signup_date = m.first_trade_date and base.journey = m.journey and base.signup_platform = m.signup_platform and base.ob_source = m.ob_source and base.flag_kra = m.flag_kra and base.workflow_type = m.workflow_type and base.flag_intent = m.flag_intent and base.fo_prepost_flag = m.fo_prepost_flag
          left join
        ( select   eq_first_trade_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    eq_first_trade_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as n on base.signup_date = n.eq_first_trade_date and base.journey = n.journey and base.signup_platform = n.signup_platform and base.ob_source = n.ob_source and base.flag_kra = n.flag_kra and base.workflow_type = n.workflow_type and base.flag_intent = n.flag_intent and base.fo_prepost_flag = n.fo_prepost_flag
          left join
        ( select   fo_first_trade_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    fo_first_trade_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as o on base.signup_date = o.fo_first_trade_date and base.journey = o.journey and base.signup_platform = o.signup_platform and base.ob_source = o.ob_source and base.flag_kra = o.flag_kra and base.workflow_type = o.workflow_type and base.flag_intent = o.flag_intent and base.fo_prepost_flag = o.fo_prepost_flag
          left join
        ( select   fo_segment_select_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    fo_segment_select_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01'))
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as o2 on base.signup_date = o2.fo_segment_select_dt and base.journey = o2.journey and base.signup_platform = o2.signup_platform and base.ob_source = o2.ob_source and base.flag_kra = o2.flag_kra and base.workflow_type = o2.workflow_type and base.flag_intent = o2.flag_intent and base.fo_prepost_flag = o2.fo_prepost_flag
          left join
        ( select   fo_readiness_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    fo_readiness_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01'))
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as o3 on base.signup_date = o3.fo_readiness_date and base.journey = o3.journey and base.signup_platform = o3.signup_platform and base.ob_source = o3.ob_source and base.flag_kra = o3.flag_kra and base.workflow_type = o3.workflow_type and base.flag_intent = o3.flag_intent and base.fo_prepost_flag = o3.fo_prepost_flag
          left join
        ( select   mtf_segment_select_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    mtf_segment_select_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01'))
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as o4 on base.signup_date = o4.mtf_segment_select_dt and base.journey = o4.journey and base.signup_platform = o4.signup_platform and base.ob_source = o4.ob_source and base.flag_kra = o4.flag_kra and base.workflow_type = o4.workflow_type and base.flag_intent = o4.flag_intent and base.fo_prepost_flag = o4.fo_prepost_flag
          left join
        ( select   mtf_readiness_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    mtf_readiness_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01'))
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as o5 on base.signup_date = o5.mtf_readiness_date and base.journey = o5.journey and base.signup_platform = o5.signup_platform and base.ob_source = o5.ob_source and base.flag_kra = o5.flag_kra and base.workflow_type = o5.workflow_type and base.flag_intent = o5.flag_intent and base.fo_prepost_flag = o5.fo_prepost_flag
          left join
        ( select   mtf_first_trade_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    mtf_first_trade_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01'))
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as o6 on base.signup_date = o6.mtf_first_trade_date and base.journey = o6.journey and base.signup_platform = o6.signup_platform and base.ob_source = o6.ob_source and base.flag_kra = o6.flag_kra and base.workflow_type = o6.workflow_type and base.flag_intent = o6.flag_intent and base.fo_prepost_flag = o6.fo_prepost_flag
          left join
        ( select   pan_created_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    pan_created_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as p on base.signup_date = p.pan_created_date and base.journey = p.journey and base.signup_platform = p.signup_platform and base.ob_source = p.ob_source and base.flag_kra = p.flag_kra and base.workflow_type = p.workflow_type and base.flag_intent = p.flag_intent and base.fo_prepost_flag = p.fo_prepost_flag
          left join
        ( select   aadhar_validation_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    aadhar_validation_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as q on base.signup_date = q.aadhar_validation_date and base.journey = q.journey and base.signup_platform = q.signup_platform and base.ob_source = q.ob_source and base.flag_kra = q.flag_kra and base.workflow_type = q.workflow_type and base.flag_intent = q.flag_intent and base.fo_prepost_flag = q.fo_prepost_flag
          left join
        ( select   all_docs_submit_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    all_docs_submit_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as r on base.signup_date = r.all_docs_submit_date and base.journey = r.journey and base.signup_platform = r.signup_platform and base.ob_source = r.ob_source and base.flag_kra = r.flag_kra and base.workflow_type = r.workflow_type and base.flag_intent = r.flag_intent and base.fo_prepost_flag = r.fo_prepost_flag
          left join
        ( select   all_docs_verified_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    all_docs_verified_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as s on base.signup_date = s.all_docs_verified_date and base.journey = s.journey and base.signup_platform = s.signup_platform and base.ob_source = s.ob_source and base.flag_kra = s.flag_kra and base.workflow_type = s.workflow_type and base.flag_intent = s.flag_intent and base.fo_prepost_flag = s.fo_prepost_flag
          left join
        ( select   readiness_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    readiness_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as t on base.signup_date = t.readiness_date and base.journey = t.journey and base.signup_platform = t.signup_platform and base.ob_source = t.ob_source and base.flag_kra = t.flag_kra and base.workflow_type = t.workflow_type and base.flag_intent = t.flag_intent and base.fo_prepost_flag = t.fo_prepost_flag
          left join
        ( select   funds_add_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    funds_add_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as u on base.signup_date = u.funds_add_date and base.journey = u.journey and base.signup_platform = u.signup_platform and base.ob_source = u.ob_source and base.flag_kra = u.flag_kra and base.workflow_type = u.workflow_type and base.flag_intent = u.flag_intent and base.fo_prepost_flag = u.fo_prepost_flag
          left join
        ( select   first_mf_transacted, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    first_mf_transacted >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as v on base.signup_date = v.first_mf_transacted and base.journey = v.journey and base.signup_platform = v.signup_platform and base.ob_source = v.ob_source and base.flag_kra = v.flag_kra and base.workflow_type = v.workflow_type and base.flag_intent = v.flag_intent and base.fo_prepost_flag = v.fo_prepost_flag
          left join
        ( select   email_verified_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    email_verified_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as w on base.signup_date = w.email_verified_dt and base.journey = w.journey and base.signup_platform = w.signup_platform and base.ob_source = w.ob_source and base.flag_kra = w.flag_kra and base.workflow_type = w.workflow_type and base.flag_intent = w.flag_intent and base.fo_prepost_flag = w.fo_prepost_flag
          left join
        ( select   mobile_verified_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    mobile_verified_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as x on base.signup_date = x.mobile_verified_dt and base.journey = x.journey and base.signup_platform = x.signup_platform and base.ob_source = x.ob_source and base.flag_kra = x.flag_kra and base.workflow_type = x.workflow_type and base.flag_intent = x.flag_intent and base.fo_prepost_flag = x.fo_prepost_flag
           left join
        ( select   nominee_submitted_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    nominee_submitted_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as y on base.signup_date = y.nominee_submitted_date and base.journey = y.journey and base.signup_platform = y.signup_platform and base.ob_source = y.ob_source and base.flag_kra = y.flag_kra and base.workflow_type = y.workflow_type and base.flag_intent = y.flag_intent and base.fo_prepost_flag = y.fo_prepost_flag
        left join
        ( select   first_sip_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    first_sip_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as z on base.signup_date = z.first_sip_date and base.journey = z.journey and base.signup_platform = z.signup_platform and base.ob_source = z.ob_source and base.flag_kra = z.flag_kra and base.workflow_type = z.workflow_type and base.flag_intent = z.flag_intent and base.fo_prepost_flag = z.fo_prepost_flag
        LEFT JOIN
        ( select   first_lumpsum_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    first_lumpsum_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as za on base.signup_date = za.first_lumpsum_date and base.journey = za.journey and base.signup_platform = za.signup_platform and base.ob_source = za.ob_source and base.flag_kra = za.flag_kra and base.workflow_type = za.workflow_type and base.flag_intent = za.flag_intent and base.fo_prepost_flag = za.fo_prepost_flag
        LEFT JOIN
        ( select   app_install_date, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    app_install_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) 
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as zb on base.signup_date = zb.app_install_date and base.journey = zb.journey and base.signup_platform = zb.signup_platform and base.ob_source = zb.ob_source and base.flag_kra = zb.flag_kra and base.workflow_type = zb.workflow_type and base.flag_intent = zb.flag_intent and base.fo_prepost_flag = zb.fo_prepost_flag
        LEFT JOIN
        ( select   esign_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    esign_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) and withdrawal_flag='YES'
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as zc on base.signup_date = zc.esign_dt and base.journey = zc.journey and base.signup_platform = zc.signup_platform and base.ob_source = zc.ob_source and base.flag_kra = zc.flag_kra and base.workflow_type = zc.workflow_type and base.flag_intent = zc.flag_intent and base.fo_prepost_flag = zc.fo_prepost_flag

         LEFT JOIN
        ( select   fno_proof_submit_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    fno_proof_submit_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01'))
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as zd on base.signup_date = zd.fno_proof_submit_dt and base.journey = zd.journey and base.signup_platform = zd.signup_platform and base.ob_source = zd.ob_source and base.flag_kra = zd.flag_kra and base.workflow_type = zd.workflow_type and base.flag_intent = zd.flag_intent and base.fo_prepost_flag = zd.fo_prepost_flag
        LEFT JOIN
        ( select   etf_sip_first_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    etf_sip_first_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01'))
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as ze on base.signup_date = ze.etf_sip_first_dt and base.journey = ze.journey and base.signup_platform = ze.signup_platform and base.ob_source = ze.ob_source and base.flag_kra = ze.flag_kra and base.workflow_type = ze.workflow_type and base.flag_intent = ze.flag_intent and base.fo_prepost_flag = ze.fo_prepost_flag
        LEFT JOIN
        ( select   etf_sip_first_dt, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    etf_sip_first_dt >= date(to_char(current_date - interval '12' month,'yyyy-mm-01'))
          and      first_sip_date is not null
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as zf on base.signup_date = zf.etf_sip_first_dt and base.journey = zf.journey and base.signup_platform = zf.signup_platform and base.ob_source = zf.ob_source and base.flag_kra = zf.flag_kra and base.workflow_type = zf.workflow_type and base.flag_intent = zf.flag_intent and base.fo_prepost_flag = zf.fo_prepost_flag

         LEFT JOIN
        ( select   any_product_first_trade, ob_source, signup_platform, journey, flag_kra, workflow_type, flag_intent, fo_prepost_flag, count(distinct user_id) as cnt
          from     cte_ob_data_prep
          where    any_product_first_trade >= date(to_char(current_date - interval '12' month,'yyyy-mm-01'))
          group by 1, 2, 3, 4, 5, 6, 7, 8
        ) as zg on base.signup_date = zg.any_product_first_trade and base.journey = zg.journey and base.signup_platform = zg.signup_platform and base.ob_source = zg.ob_source and base.flag_kra = zg.flag_kra and base.workflow_type = zg.workflow_type and base.flag_intent = zg.flag_intent and base.fo_prepost_flag = zg.fo_prepost_flag
 


where  (isnull(signups, 0) + isnull(optins, 0) + isnull(plan_selected, 0) + isnull(pan_created, 0) + isnull(aadhar_validated, 0) + isnull(pan_uploads, 0) + 
        isnull(photo_submitted, 0) + isnull(sign_submitted, 0) + isnull(bank_add_request, 0) + isnull(tnc_accepted, 0) + isnull(segment_selected, 0) + 
        isnull(add_per_details, 0) + isnull(all_docs_submitted, 0) + isnull(all_docs_verified, 0) + isnull(aof_verified, 0) + isnull(esigns, 0) + isnull(ir, 0) + 
        isnull(funds_added, 0) + isnull(first_trade_done, 0) + isnull(eq_first_trade_done, 0) + isnull(fo_first_trade_done, 0) + isnull(first_mf_transaction_done, 0) +
        isnull(email_kyc_done, 0) + isnull(mobile_kyc_done, 0) + isnull(nominee_submitted_done, 0) + isnull(first_sip_done,0) + isnull(first_lumpsum_done,0) + 
        isnull(app_install_done,0) + isnull(churn_by_fund,0) +
        isnull(fo_segment_selected_done,0) + isnull(fo_ir_done,0) +
        isnull(mtf_segment_selected_done,0) + isnull(mtf_ir_done,0) + isnull(mtf_first_trade_done,0) +
        isnull(fno_proof_submit_done,0) + isnull(etf_sip_new_users_total,0) + isnull(etf_sip_new_users_mf,0)+
        isnull(any_product_first_trade_done,0)
        
        ) > 0
)

SELECT  A.*, B.updated_at, c.lmtd_date
FROM    (

select   'Closed' as funnel, 'Daily' as level, signup_date::varchar as dt_wk_mnth, ob_source as channel, signup_platform, journey, flag_kra, workflow_type, flag_intent
       , fo_prepost_flag
       , signup_date as dated
       , count(distinct user_id) as signups
       , count(distinct case when optin_dt               = signup_date then user_id end) as optins
       , count(distinct case when plan_selected_dt       = signup_date then user_id end) as plan_selected
       , count(distinct case when pan_created_date       = signup_date then user_id end) as pan_created
       , count(distinct case when aadhar_validation_date = signup_date then user_id end) as aadhar_validated
       , count(distinct case when pan_uploads_dt         = signup_date then user_id end) as pan_uploads
       , count(distinct case when photo_submitted_dt     = signup_date then user_id end) as photo_submitted
       , count(distinct case when sign_submitted_dt      = signup_date then user_id end) as sign_submitted
       , count(distinct case when bank_add_request_dt    = signup_date then user_id end) as bank_add_request
       , count(distinct case when tnc_accepted_dt        = signup_date then user_id end) as tnc_accepted
       , count(distinct case when segment_select_dt      = signup_date then user_id end) as segment_selected
       , count(distinct case when add_per_details_dt     = signup_date then user_id end) as add_per_details
       , count(distinct case when all_docs_submit_date   = signup_date then user_id end) as all_docs_submitted
       , count(distinct case when all_docs_verified_date = signup_date then user_id end) as all_docs_verified
       , count(distinct case when aof_verified_dt        = signup_date then user_id end) as aof_verified
       , count(distinct case when esign_dt               = signup_date then user_id end) as esign
       , count(distinct case when readiness_date         = signup_date then user_id end) as ir
       , count(distinct case when funds_add_date         = signup_date then user_id end) as funds_added
       , count(distinct case when first_trade_date       = signup_date then user_id end) as first_trade_done
       , count(distinct case when eq_first_trade_date    = signup_date then user_id end) as eq_first_trade_done
       , count(distinct case when fo_first_trade_date    = signup_date then user_id end) as fo_first_trade_done
       , count(distinct case when fo_segment_select_dt   = signup_date then user_id end) as fo_segment_selected_done
       , count(distinct case when fo_readiness_date      = signup_date then user_id end) as fo_ir_done
       , count(distinct case when mtf_segment_select_dt  = signup_date then user_id end) as mtf_segment_selected_done
       , count(distinct case when mtf_readiness_date     = signup_date then user_id end) as mtf_ir_done
       , count(distinct case when mtf_first_trade_date   = signup_date then user_id end) as mtf_first_trade_done
       , count(distinct case when first_mf_transacted    = signup_date then user_id end) as first_mf_transaction_done
       , count(distinct case when email_verified_dt      = signup_date then user_id end) as email_kyc_done
       , count(distinct case when mobile_verified_dt     = signup_date then user_id end) as mobile_kyc_done
       , count(distinct case when nominee_submitted_date = signup_date then user_id end) as nominee_submitted_done
       , count(distinct case when first_sip_date         = signup_date then user_id end) as first_sip_done
       , count(distinct case when first_lumpsum_date     = signup_date then user_id end) as first_lumpsum_done
       , count(distinct case when app_install_date       = signup_date then user_id end) as app_install_done
       , count(distinct case when esign_dt               = signup_date and withdrawal_flag='YES' then user_id end) as churn_by_fund
       , count(distinct case when fno_proof_submit_dt = signup_date then user_id end) as fno_proof_submit_done
       , count(distinct case when etf_sip_first_dt    = signup_date then user_id end) as etf_sip_new_users_total
       , count(distinct case when etf_sip_first_dt    = signup_date and first_sip_date is not null then user_id end) as etf_sip_new_users_mf
       , count(distinct case when any_product_first_trade = signup_date then user_id end) as any_product_first_trade_done
       
from     cte_ob_data_prep
where    signup_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01'))
group by 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11

union all

select    'Closed' as funnel, 'Weekly' as level, a.signup_week::varchar as dt_wk_mnth, ob_source as channel, signup_platform, journey, flag_kra, workflow_type, flag_intent
        , fo_prepost_flag
        , max(signup_date) as dated
        , count(distinct user_id) as signups
        , count(distinct case when optin_dt               >= startdt and optin_dt               <= enddt then user_id end) as optins
        , count(distinct case when plan_selected_dt       >= startdt and plan_selected_dt       <= enddt then user_id end) as plan_selected
        , count(distinct case when pan_created_date       >= startdt and pan_created_date       <= enddt then user_id end) as pan_created
        , count(distinct case when aadhar_validation_date >= startdt and aadhar_validation_date <= enddt then user_id end) as aadhar_validated
        , count(distinct case when pan_uploads_dt         >= startdt and pan_uploads_dt         <= enddt then user_id end) as pan_uploads
        , count(distinct case when photo_submitted_dt     >= startdt and photo_submitted_dt     <= enddt then user_id end) as photo_submitted
        , count(distinct case when sign_submitted_dt      >= startdt and sign_submitted_dt      <= enddt then user_id end) as sign_submitted
        , count(distinct case when bank_add_request_dt    >= startdt and bank_add_request_dt    <= enddt then user_id end) as bank_add_request
        , count(distinct case when tnc_accepted_dt        >= startdt and tnc_accepted_dt        <= enddt then user_id end) as tnc_accepted
        , count(distinct case when segment_select_dt      >= startdt and segment_select_dt      <= enddt then user_id end) as segment_selected
        , count(distinct case when add_per_details_dt     >= startdt and add_per_details_dt     <= enddt then user_id end) as add_per_details
        , count(distinct case when all_docs_submit_date   >= startdt and all_docs_submit_date   <= enddt then user_id end) as all_docs_submitted
        , count(distinct case when all_docs_verified_date >= startdt and all_docs_verified_date <= enddt then user_id end) as all_docs_verified
        , count(distinct case when aof_verified_dt        >= startdt and aof_verified_dt        <= enddt then user_id end) as aof_verified
        , count(distinct case when esign_dt               >= startdt and esign_dt               <= enddt then user_id end) as esign
        , count(distinct case when readiness_date         >= startdt and readiness_date         <= enddt then user_id end) as ir
        , count(distinct case when funds_add_date         >= startdt and funds_add_date         <= enddt then user_id end) as funds_added
        , count(distinct case when first_trade_date       >= startdt and first_trade_date       <= enddt then user_id end) as first_trade_done
        , count(distinct case when eq_first_trade_date    >= startdt and eq_first_trade_date    <= enddt then user_id end) as eq_first_trade_done
        , count(distinct case when fo_first_trade_date    >= startdt and fo_first_trade_date    <= enddt then user_id end) as fo_first_trade_done
        , count(distinct case when fo_segment_select_dt   >= startdt and fo_segment_select_dt   <= enddt then user_id end) as fo_segment_selected_done
        , count(distinct case when fo_readiness_date      >= startdt and fo_readiness_date      <= enddt then user_id end) as fo_ir_done
        , count(distinct case when mtf_segment_select_dt  >= startdt and mtf_segment_select_dt  <= enddt then user_id end) as mtf_segment_selected_done
        , count(distinct case when mtf_readiness_date     >= startdt and mtf_readiness_date     <= enddt then user_id end) as mtf_ir_done
        , count(distinct case when mtf_first_trade_date   >= startdt and mtf_first_trade_date   <= enddt then user_id end) as mtf_first_trade_done
        , count(distinct case when first_mf_transacted    >= startdt and first_mf_transacted    <= enddt then user_id end) as first_mf_transaction_done
        , count(distinct case when email_verified_dt      >= startdt and email_verified_dt      <= enddt then user_id end) as email_kyc_done
        , count(distinct case when mobile_verified_dt     >= startdt and mobile_verified_dt     <= enddt then user_id end) as mobile_kyc_done
        , count(distinct case when nominee_submitted_date >= startdt and nominee_submitted_date <= enddt then user_id end) as nominee_submitted_done
        , count(distinct case when first_sip_date         >= startdt and first_sip_date         <= enddt then user_id end) as first_sip_done
        , count(distinct case when first_lumpsum_date     >= startdt and first_lumpsum_date     <= enddt then user_id end) as first_lumpsum_done
        , count(distinct case when app_install_date       >= startdt and app_install_date       <= enddt then user_id end) as app_install_done
        , count(distinct case when esign_dt               >= startdt and esign_dt               <= enddt and withdrawal_flag='YES' then user_id end) as churn_by_fund
        , count(distinct case when fno_proof_submit_dt >= startdt and fno_proof_submit_dt <= enddt then user_id end) as fno_proof_submit_done
        , count(distinct case when etf_sip_first_dt    >= startdt and etf_sip_first_dt    <= enddt then user_id end) as etf_sip_new_users_total
        , count(distinct case when etf_sip_first_dt    >= startdt and etf_sip_first_dt    <= enddt and first_sip_date is not null then user_id end) as etf_sip_new_users_mf
        , count(distinct case when any_product_first_trade >= startdt and any_product_first_trade <= enddt then user_id end) as any_product_first_trade_done

from      cte_ob_data_prep as a
                                      left join
        ( select   signup_week, min(signup_date) as startdt, max(signup_date) as enddt
          from     cte_ob_data_prep
          group by signup_week
        ) as b
          on a.signup_week = b.signup_week
where     signup_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01'))
group by  1, 2, 3, 4, 5, 6, 7, 8, 9, 10

union all

select    'Closed' as funnel, 'Monthly' as level, a.signup_month::varchar as dt_wk_mnth, ob_source as channel, signup_platform, journey, flag_kra, workflow_type, flag_intent
        , fo_prepost_flag
        , max(signup_date) as dated
        , count(distinct user_id) as signups
        , count(distinct case when optin_dt               >= startdt and optin_dt               <= enddt then user_id end) as optins
        , count(distinct case when plan_selected_dt       >= startdt and plan_selected_dt       <= enddt then user_id end) as plan_selected
        , count(distinct case when pan_created_date       >= startdt and pan_created_date       <= enddt then user_id end) as pan_created
        , count(distinct case when aadhar_validation_date >= startdt and aadhar_validation_date <= enddt then user_id end) as aadhar_validated
        , count(distinct case when pan_uploads_dt         >= startdt and pan_uploads_dt         <= enddt then user_id end) as pan_uploads
        , count(distinct case when photo_submitted_dt     >= startdt and photo_submitted_dt     <= enddt then user_id end) as photo_submitted
        , count(distinct case when sign_submitted_dt      >= startdt and sign_submitted_dt      <= enddt then user_id end) as sign_submitted
        , count(distinct case when bank_add_request_dt    >= startdt and bank_add_request_dt    <= enddt then user_id end) as bank_add_request
        , count(distinct case when tnc_accepted_dt        >= startdt and tnc_accepted_dt        <= enddt then user_id end) as tnc_accepted
        , count(distinct case when segment_select_dt      >= startdt and segment_select_dt      <= enddt then user_id end) as segment_selected
        , count(distinct case when add_per_details_dt     >= startdt and add_per_details_dt     <= enddt then user_id end) as add_per_details
        , count(distinct case when all_docs_submit_date   >= startdt and all_docs_submit_date   <= enddt then user_id end) as all_docs_submitted
        , count(distinct case when all_docs_verified_date >= startdt and all_docs_verified_date <= enddt then user_id end) as all_docs_verified
        , count(distinct case when aof_verified_dt        >= startdt and aof_verified_dt        <= enddt then user_id end) as aof_verified
        , count(distinct case when esign_dt               >= startdt and esign_dt               <= enddt then user_id end) as esign
        , count(distinct case when readiness_date         >= startdt and readiness_date         <= enddt then user_id end) as ir
        , count(distinct case when funds_add_date         >= startdt and funds_add_date         <= enddt then user_id end) as funds_added
        , count(distinct case when first_trade_date       >= startdt and first_trade_date       <= enddt then user_id end) as first_trade_done
        , count(distinct case when eq_first_trade_date    >= startdt and eq_first_trade_date    <= enddt then user_id end) as eq_first_trade_done
        , count(distinct case when fo_first_trade_date    >= startdt and fo_first_trade_date    <= enddt then user_id end) as fo_first_trade_done
        , count(distinct case when fo_segment_select_dt   >= startdt and fo_segment_select_dt   <= enddt then user_id end) as fo_segment_selected_done
        , count(distinct case when fo_readiness_date      >= startdt and fo_readiness_date      <= enddt then user_id end) as fo_ir_done
        , count(distinct case when mtf_segment_select_dt  >= startdt and mtf_segment_select_dt  <= enddt then user_id end) as mtf_segment_selected_done
        , count(distinct case when mtf_readiness_date     >= startdt and mtf_readiness_date     <= enddt then user_id end) as mtf_ir_done
        , count(distinct case when mtf_first_trade_date   >= startdt and mtf_first_trade_date   <= enddt then user_id end) as mtf_first_trade_done
        , count(distinct case when first_mf_transacted    >= startdt and first_mf_transacted    <= enddt then user_id end) as first_mf_transaction_done
        , count(distinct case when email_verified_dt      >= startdt and email_verified_dt      <= enddt then user_id end) as email_kyc_done
        , count(distinct case when mobile_verified_dt     >= startdt and mobile_verified_dt     <= enddt then user_id end) as mobile_kyc_done
        , count(distinct case when nominee_submitted_date >= startdt and nominee_submitted_date <= enddt then user_id end) as nominee_submitted_done
        , count(distinct case when first_sip_date         >= startdt and first_sip_date         <= enddt then user_id end) as first_sip_done
        , count(distinct case when first_lumpsum_date     >= startdt and first_lumpsum_date     <= enddt then user_id end) as first_lumpsum_done
        , count(distinct case when app_install_date       >= startdt and app_install_date       <= enddt then user_id end) as app_install_done
        , count(distinct case when esign_dt               >= startdt and esign_dt               <= enddt and withdrawal_flag='YES' then user_id end) as churn_by_fund
        , count(distinct case when fno_proof_submit_dt >= startdt and fno_proof_submit_dt <= enddt then user_id end) as fno_proof_submit_done
        , count(distinct case when etf_sip_first_dt    >= startdt and etf_sip_first_dt    <= enddt then user_id end) as etf_sip_new_users_total
        , count(distinct case when etf_sip_first_dt    >= startdt and etf_sip_first_dt     <= enddt and first_sip_date is not null then user_id end) as etf_sip_new_users_mf
        , count(distinct case when any_product_first_trade >= startdt and any_product_first_trade <= enddt then user_id end) as any_product_first_trade_done
       
from      cte_ob_data_prep as a
                                      left join
        ( select   signup_month, min(signup_date) as startdt, max(signup_date) as enddt
          from     cte_ob_data_prep
          group by signup_month
        ) as b
          on a.signup_month = b.signup_month
where     signup_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01'))
group by  1, 2, 3, 4, 5, 6, 7, 8, 9, 10

union all

(select    'Closed' as funnel, 'Monthly-LMTD' as level, a.signup_month::varchar as dt_wk_mnth, ob_source as channel, signup_platform, journey, flag_kra, workflow_type, flag_intent
        , fo_prepost_flag
        , max(signup_date) as dated
        , count(distinct user_id) as signups
        , count(distinct case when optin_dt               >= startdt and optin_dt               <= enddt then user_id end) as optins
        , count(distinct case when plan_selected_dt       >= startdt and plan_selected_dt       <= enddt then user_id end) as plan_selected
        , count(distinct case when pan_created_date       >= startdt and pan_created_date       <= enddt then user_id end) as pan_created
        , count(distinct case when aadhar_validation_date >= startdt and aadhar_validation_date <= enddt then user_id end) as aadhar_validated
        , count(distinct case when pan_uploads_dt         >= startdt and pan_uploads_dt         <= enddt then user_id end) as pan_uploads
        , count(distinct case when photo_submitted_dt     >= startdt and photo_submitted_dt     <= enddt then user_id end) as photo_submitted
        , count(distinct case when sign_submitted_dt      >= startdt and sign_submitted_dt      <= enddt then user_id end) as sign_submitted
        , count(distinct case when bank_add_request_dt    >= startdt and bank_add_request_dt    <= enddt then user_id end) as bank_add_request
        , count(distinct case when tnc_accepted_dt        >= startdt and tnc_accepted_dt        <= enddt then user_id end) as tnc_accepted
        , count(distinct case when segment_select_dt      >= startdt and segment_select_dt      <= enddt then user_id end) as segment_selected
        , count(distinct case when add_per_details_dt     >= startdt and add_per_details_dt     <= enddt then user_id end) as add_per_details
        , count(distinct case when all_docs_submit_date   >= startdt and all_docs_submit_date   <= enddt then user_id end) as all_docs_submitted
        , count(distinct case when all_docs_verified_date >= startdt and all_docs_verified_date <= enddt then user_id end) as all_docs_verified
        , count(distinct case when aof_verified_dt        >= startdt and aof_verified_dt        <= enddt then user_id end) as aof_verified
        , count(distinct case when esign_dt               >= startdt and esign_dt               <= enddt then user_id end) as esign
        , count(distinct case when readiness_date         >= startdt and readiness_date         <= enddt then user_id end) as ir
        , count(distinct case when funds_add_date         >= startdt and funds_add_date         <= enddt then user_id end) as funds_added
        , count(distinct case when first_trade_date       >= startdt and first_trade_date       <= enddt then user_id end) as first_trade_done
        , count(distinct case when eq_first_trade_date    >= startdt and eq_first_trade_date    <= enddt then user_id end) as eq_first_trade_done
        , count(distinct case when fo_first_trade_date    >= startdt and fo_first_trade_date    <= enddt then user_id end) as fo_first_trade_done
        , count(distinct case when fo_segment_select_dt   >= startdt and fo_segment_select_dt   <= enddt then user_id end) as fo_segment_selected_done
        , count(distinct case when fo_readiness_date      >= startdt and fo_readiness_date      <= enddt then user_id end) as fo_ir_done
        , count(distinct case when mtf_segment_select_dt  >= startdt and mtf_segment_select_dt  <= enddt then user_id end) as mtf_segment_selected_done
        , count(distinct case when mtf_readiness_date     >= startdt and mtf_readiness_date     <= enddt then user_id end) as mtf_ir_done
        , count(distinct case when mtf_first_trade_date   >= startdt and mtf_first_trade_date   <= enddt then user_id end) as mtf_first_trade_done
        , count(distinct case when first_mf_transacted    >= startdt and first_mf_transacted    <= enddt then user_id end) as first_mf_transaction_done
        , count(distinct case when email_verified_dt      >= startdt and email_verified_dt      <= enddt then user_id end) as email_kyc_done
        , count(distinct case when mobile_verified_dt     >= startdt and mobile_verified_dt     <= enddt then user_id end) as mobile_kyc_done
        , count(distinct case when nominee_submitted_date >= startdt and nominee_submitted_date <= enddt then user_id end) as nominee_submitted_done
        , count(distinct case when first_sip_date         >= startdt and first_sip_date         <= enddt then user_id end) as first_sip_done
        , count(distinct case when first_lumpsum_date     >= startdt and first_lumpsum_date     <= enddt then user_id end) as first_lumpsum_done
        , count(distinct case when app_install_date       >= startdt and app_install_date       <= enddt then user_id end) as app_install_done
        , count(distinct case when esign_dt               >= startdt and esign_dt               <= enddt and withdrawal_flag='YES' then user_id end) as churn_by_fund
        , count(distinct case when fno_proof_submit_dt >= startdt and fno_proof_submit_dt <= enddt then user_id end) as fno_proof_submit_done
        , count(distinct case when etf_sip_first_dt    >= startdt and etf_sip_first_dt    <= enddt then user_id end) as etf_sip_new_users_total
        , count(distinct case when etf_sip_first_dt    >= startdt and etf_sip_first_dt    <= enddt and first_sip_date is not null then user_id end) as etf_sip_new_users_mf
        , count(distinct case when any_product_first_trade >= startdt and any_product_first_trade <= enddt then user_id end) as any_product_first_trade_done

        
from      cte_ob_data_prep as a
                                      left join
         ( select   signup_month, min(signup_date) as startdt, max(signup_date) as enddt
          from   
          (select distinct signup_month,signup_date, trade_dt from cte_ob_data_prep  a 
          left join 
          (SELECT trade_dt 
FROM analytics_team.prt_trading_days_rnk
WHERE rnk = (
    SELECT MAX(rnk)
    FROM analytics_team.prt_trading_days_rnk
    WHERE trade_dt >= DATE_TRUNC('month', CURRENT_DATE)
)) b 

on to_char(signup_date,'yyyy-mm') = to_char(trade_dt,'yyyy-mm'))
where signup_date<=trade_dt
         
          group by signup_month) as b
          on a.signup_month = b.signup_month
where     signup_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) and signup_date<=enddt
--and       cast(to_char(date(signup_date), 'dd') as int) <= cast(to_char(current_date, 'dd') as int)
group by  1, 2, 3, 4, 5, 6, 7, 8, 9, 10)

union all

select 'Open' as funnel, 'Daily' as level, dated::varchar as dt_wk_mnth, channel, signup_platform, journey, flag_kra, workflow_type, flag_intent
     , fo_prepost_flag
     , dated
     , signups, optins, plan_selected, pan_created, aadhar_validated, pan_uploads, photo_submitted, sign_submitted, bank_add_request, tnc_accepted, segment_selected
     , add_per_details, all_docs_submitted, all_docs_verified, aof_verified, esigns, ir, funds_added, first_trade_done, eq_first_trade_done, fo_first_trade_done
     , fo_segment_selected_done, fo_ir_done, mtf_segment_selected_done, mtf_ir_done, mtf_first_trade_done
     , first_mf_transaction_done, email_kyc_done, mobile_kyc_done, nominee_submitted_done, first_sip_done, first_lumpsum_done, app_install_done, churn_by_fund
     , fno_proof_submit_done, etf_sip_new_users_total, etf_sip_new_users_mf ,  any_product_first_trade_done
from   cte_open

) AS A
  LEFT JOIN
(select MAX(updated_at) as updated_at from cte_ob_data_prep) AS B
ON 1=1
LEFT JOIN
(SELECT trade_dt as lmtd_date, rnk
FROM analytics_team.prt_trading_days_rnk
WHERE rnk = (
    SELECT MAX(rnk)
    FROM analytics_team.prt_trading_days_rnk
    WHERE trade_dt >= DATE_TRUNC('month', CURRENT_DATE)
)) AS C
on  to_char(dated,'yyyy-mm') = to_char(lmtd_date,'yyyy-mm'));

  
COMMIT;


-- -----------------------------------------------------------------------------
-- STEP 4 — Swap staging into prod (truncate + insert)
-- -----------------------------------------------------------------------------
BEGIN;
  TRUNCATE TABLE analytics_team.vw_ob_funnel_data_workflow_pratham_2509_testing;
COMMIT;

BEGIN;
  INSERT INTO analytics_team.vw_ob_funnel_data_workflow_pratham_2509_testing
  SELECT *
  FROM analytics_team.vw_ob_funnel_data_workflow_pratham_2509_testing_stg;
COMMIT;

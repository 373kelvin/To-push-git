-- Redash query export
-- id: 21200
-- name: TAX HARVEST new change
-- created_at: 2026-02-23T10:38:11.817Z
-- updated_at: 2026-02-24T04:18:55.660Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- create or replace view analytics_team.vw_tax_harvest_data as 

select 
    u.user_id,
    t.thd_ucc as ucc, 

    json_extract_path_text(
        json_extract_array_element_text(
            json_extract_path_text(
                substring(
                    t.thd_json_string, 2, length(t.thd_json_string) - 2
                ), 'realstcg'
            ), 0
        ), 'realized_short_term_gains_(stcg)'
    )::float as real_stcg,

  

    json_extract_path_text(
        json_extract_array_element_text(
            json_extract_path_text(
                substring(
                    t.thd_json_string, 2, length(t.thd_json_string) - 2
                ), 'unrealstcl'
            ), 0
        ), 'unrealized_short_term_losses_stcl'
    )::float as unreal_stcl,

    json_extract_path_text(
        json_extract_array_element_text(
            json_extract_path_text(
                substring(
                    t.thd_json_string, 2, length(t.thd_json_string) - 2
                ), 'realltcg'
            ), 0
        ), 'realized_long_term_gain_ltcg'
    )::float as real_ltcg,

    json_extract_path_text(
        json_extract_array_element_text(
            json_extract_path_text(
                json_extract_array_element_text(
                    t.thd_json_string,0
                ), 'netrealltg'
            ), 0
        ), 'net_realized_long_term_gains_ltcg'
    )::float as net_real_ltcg ,

    json_extract_path_text(
        json_extract_array_element_text(
            json_extract_path_text(
                json_extract_array_element_text(
                    t.thd_json_string,0
                ), 'unrealltcl'
            ), 0
        ), 'unrealized_long_term_losses_ltcl'
    )::float as unreal_ltcl ,

    json_extract_path_text(
        json_extract_array_element_text(
            json_extract_path_text(
                json_extract_array_element_text(
                    t.thd_json_string,0
                ), 'stlopportunity'
            ), 0
        ), 'short_term_tax_loss_harvesting_opportunity'
    )::float as short_term_loss_oppurtunity ,

    json_extract_path_text(
        json_extract_array_element_text(
            json_extract_path_text(
                json_extract_array_element_text(
                    t.thd_json_string,0
                ), 'ltlopportunity'
            ), 0
        ), 'long_term_tax_loss_harvesting_opportunity'
    )::float as long_term_loss_oppurtunity ,


    json_extract_path_text(
        json_extract_array_element_text(
            json_extract_path_text(
                json_extract_array_element_text(
                    t.thd_json_string,0
                ), 'gainopportunity'
            ), 0
        ), 'tax_gain_harvesting_opportunity'
    )::float as tax_gain_opportunity ,
    
    json_extract_path_text(
        json_extract_array_element_text(
            json_extract_path_text(
                json_extract_array_element_text(
                    t.thd_json_string,0
                ), 'unrealltg'
            ), 0
        ), 'unrealized_long_term_gains'
    )::float as unrealized_long_term_gains
 

from dbo.thd_tax_harvst_report_data t

left join mf_paytmmoney.user_onboarding_details u
    on t.thd_ucc = u.equity_ucc

where is_valid_json(
    substring(t.thd_json_string, 2, length(t.thd_json_string) - 2)
)

limit 1000;

-- Redash query export
-- id: 21118
-- name: TAX HARVEST
-- created_at: 2026-02-17T12:20:16.000Z
-- updated_at: 2026-02-17T12:21:57.489Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
create or replace view analytics_team.vw_tax_harvest_data as 

select thd_ucc as ucc, 
json_extract_path_text(
    json_extract_array_element_text(
        json_extract_path_text(
            substring(
                thd_json_string, 2, length(thd_json_string) - 2
            ), 'realstcg'
        ), 0
    ), 'realized_short_term_gains_(stcg)'
)::float as real_stcg,

json_extract_path_text(
    json_extract_array_element_text(
        json_extract_path_text(
            substring(
                thd_json_string, 2, length(thd_json_string) - 2
            ), 'realltcg'
        ), 0
    ), 'realized_long_term_gain_ltcg'
)::float as real_ltcg,

json_extract_path_text(
    json_extract_array_element_text(
        json_extract_path_text(
            json_extract_array_element_text(
                thd_json_string,0
            ), 'netrealltg'
        ), 0
    ), 'net_realized_long_term_gains_ltcg'
)::float as net_real_ltcg ,

json_extract_path_text(
    json_extract_array_element_text(
        json_extract_path_text(
            json_extract_array_element_text(
                thd_json_string,0
            ), 'unrealltcl'
        ), 0
    ), 'unrealized_long_term_losses_ltcl'
)::float as unreal_ltcl ,


json_extract_path_text(
    json_extract_array_element_text(
        json_extract_path_text(
            json_extract_array_element_text(
                thd_json_string,0
            ), 'stlopportunity'
        ), 0
    ), 'short_term_tax_loss_harvesting_opportunity'
)::float as short_term_loss_oppurtunity ,


json_extract_path_text(
    json_extract_array_element_text(
        json_extract_path_text(
            json_extract_array_element_text(
                thd_json_string,0
            ), 'ltlopportunity'
        ), 0
    ), 'long_term_tax_loss_harvesting_opportunity'
)::float as long_term_loss_oppurtunity 



from dbo.thd_tax_harvst_report_data where is_valid_json(substring(thd_json_string, 2, length(thd_json_string) - 2))

-- One row per complaint per status version. A complaint that went from
-- In progress to Closed has two rows. The current version of each complaint
-- has is_current = true.

with history as (

    select * from {{ ref('int_complaint_history__products_remapped') }}

)

select
    -- keys
    complaint_id,
    {{ make_key('product', 'sub_product') }} as product_key,
    {{ make_key('issue', 'sub_issue') }} as issue_key,
    company_name,
    state_code,
    date_received,

    -- the values that change
    company_response,
    company_public_response,
    company_response in (
        'Closed with monetary relief',
        'Closed with non-monetary relief'
    )                                        as is_relief,

    -- when this version was true
    dbt_valid_from                           as valid_from,
    coalesce(
        dbt_valid_to, cast('9999-12-31' as timestamp)
    )                                        as valid_to,
    dbt_valid_to is null                     as is_current

from history

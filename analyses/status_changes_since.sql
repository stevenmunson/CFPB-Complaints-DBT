-- Compare each complaint's status on a past date with today,
-- for complaints the snapshot had already seen on that date.

{% set as_of = '2026-11-16' %}

with snapshot as (

    select * from {{ ref('complaints_snapshot') }}

),

seen_by_then as (

    select distinct complaint_id
    from snapshot
    where dbt_valid_from < '{{ as_of }}'

)

select
    company_response,
    count(*) filter (
        where dbt_valid_from < '{{ as_of }}'
        and (dbt_valid_to is null or dbt_valid_to >= '{{ as_of }}')
    ) as then_count,
    count(*) filter (where dbt_valid_to is null) as today_count
from snapshot
where complaint_id in (select complaint_id from seen_by_then)
group by company_response
order by company_response
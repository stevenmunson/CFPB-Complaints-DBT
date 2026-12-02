-- The same product fix as int_complaints__products_remapped, applied to every
-- status version in complaints_snapshot. This is the second copy of this
-- logic: if a third model ever needs it, turn it into a macro.

with snapshot as (

    select * from {{ ref('complaints_snapshot') }}

),

product_mapping as (

    select * from {{ ref('product_mapping') }}

),

remapped as (

    select
        snapshot.* exclude (product),
        case
            when snapshot.product = 'Credit card or prepaid card'
                then product_mapping.new_product
            else snapshot.product
        end as product
    from snapshot
    left join product_mapping
        on
            snapshot.product = product_mapping.old_product
            and snapshot.sub_product = product_mapping.old_sub_product

)

select * from remapped
where product is distinct from 'Prepaid card'

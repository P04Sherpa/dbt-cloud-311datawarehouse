{{
    config(
        materialized='table'
    )
}}

with location_dimension_motor_vehicle_collisions as (
    select * from {{ ref('location_dimension_motor_vehicle_collisions') }}
),

conformed_location_dimension as (
    select * from {{ ref('conformed_location_dimension') }}
),

vehicle_type_dimension_motor_vehicle_collision as (
    select * from {{ ref('vehicle_type_dimension_motor_vehicle_collision') }}
),

contributing_factor_motor_vehicle_collisions as (
    select * from {{ ref('contributing_factor_motor_vehicle_collisions') }}
),

date_dimension as (
    select * from {{ ref('date_dimension') }}
),

all_collisions as (
    select * from {{ ref('motor_vehicle_collisions') }}
)

select
    cld.location_dimension_id,
    cld_shared.conformed_location_id,
    vd.vehicle_type_dimension_id,
    cfd.contributing_factor_dimension_id,
    dd.date_dim_id,
    1 as collisions_count
from all_collisions acl
left join conformed_location_dimension as cld_shared
    on cld_shared.borough = case
        when acl.borough is null
          or trim(cast(acl.borough as string)) = ''
          or upper(trim(cast(acl.borough as string))) in ('NO BOROUGH', 'NA')
            then 'UNKNOWN'
        else upper(trim(cast(acl.borough as string)))
    end
   and cld_shared.zip_code = case
        when acl.zip_code is null
          or trim(cast(acl.zip_code as string)) = ''
          or upper(trim(cast(acl.zip_code as string))) in ('NO ZIPCODE', 'NA')
            then 'UNKNOWN'
        else regexp_replace(trim(cast(acl.zip_code as string)), r'\.0$', '')
    end
left join location_dimension_motor_vehicle_collisions cld
    on coalesce(cast(acl.zip_code as string), 'NA') = coalesce(cast(cld.zip_code as string), 'NA')
   and coalesce(acl.borough, 'NA') = coalesce(cld.borough, 'NA')
   and coalesce(cast(acl.longitude as string), 'NA') = coalesce(cast(cld.longitude as string), 'NA')
   and coalesce(cast(acl.latitude as string), 'NA') = coalesce(cast(cld.latitude as string), 'NA')
left join vehicle_type_dimension_motor_vehicle_collision vd
    on coalesce(acl.vehicle_type_code1, 'NA') = coalesce(vd.vehicle_type_code1, 'NA')
   and coalesce(acl.vehicle_type_code2, 'NA') = coalesce(vd.vehicle_type_code2, 'NA')
   and coalesce(acl.vehicle_type_code_3, 'NA') = coalesce(vd.vehicle_type_code_3, 'NA')
   and coalesce(acl.vehicle_type_code_4, 'NA') = coalesce(vd.vehicle_type_code_4, 'NA')
   and coalesce(acl.vehicle_type_code_5, 'NA') = coalesce(vd.vehicle_type_code_5, 'NA')
left join contributing_factor_motor_vehicle_collisions cfd
    on coalesce(acl.contributing_factor_vehicle_1, 'NA') = coalesce(cfd.contributing_factor_vehicle_1, 'NA')
   and coalesce(acl.contributing_factor_vehicle_2, 'NA') = coalesce(cfd.contributing_factor_vehicle_2, 'NA')
   and coalesce(acl.contributing_factor_vehicle_3, 'NA') = coalesce(cfd.contributing_factor_vehicle_3, 'NA')
   and coalesce(acl.contributing_factor_vehicle_4, 'NA') = coalesce(cfd.contributing_factor_vehicle_4, 'NA')
   and coalesce(acl.contributing_factor_vehicle_5, 'NA') = coalesce(cfd.contributing_factor_vehicle_5, 'NA')
left join date_dimension dd
    on date(acl.crash_date) = dd.full_date
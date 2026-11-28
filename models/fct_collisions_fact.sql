{{
    config(
        materialized='table'
    )
}}
with location_dimension_motor_vehicle_collisions as (
    select * from {{ ref('location_dimension_motor_vehicle_collisions') }}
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
    vd.vehicle_type_dimension_id,
    cfd.contributing_factor_dimension_id,
    dd.date_dim_id,
    1 as collisions_count
from all_collisions acl
left join location_dimension_motor_vehicle_collisions cld
    using (zip_code, borough, longitude, latitude)
left join vehicle_type_dimension_motor_vehicle_collision vd
    using (vehicle_type_code1, vehicle_type_code2, vehicle_type_code_3, vehicle_type_code_4, vehicle_type_code_5)
left join contributing_factor_motor_vehicle_collisions cfd
    using (contributing_factor_vehicle_1, contributing_factor_vehicle_2, contributing_factor_vehicle_3, contributing_factor_vehicle_4, contributing_factor_vehicle_5)
left join date_dimension dd
    on safe_cast(acl.crash_date as date) = dd.full_date
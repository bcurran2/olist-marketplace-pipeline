{{ config(materialized='table') }}

with points as (

    select * from {{ ref('stg_geolocation') }}
    where is_inside_brazil

),

coordinates as (

    select
        zip_code_prefix,
        median(latitude)    as latitude,
        median(longitude)   as longitude,
        count(*)            as point_count
    from points
    group by zip_code_prefix

),

place_counts as (

    select
        zip_code_prefix,
        city,
        state,
        count(*) as points_for_place
    from points
    group by zip_code_prefix, city, state

),

most_common_place as (

    select
        zip_code_prefix,
        city,
        state
    from place_counts
    qualify row_number() over (
        partition by zip_code_prefix
        order by points_for_place desc, city, state
    ) = 1

)

select
    c.zip_code_prefix,
    p.city,
    p.state,
    c.latitude,
    c.longitude,
    c.point_count
from coordinates as c
inner join most_common_place as p
    on c.zip_code_prefix = p.zip_code_prefix
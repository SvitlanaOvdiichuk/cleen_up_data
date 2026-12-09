with users_parsed as (
    /* Preparing user data.
       Standardize dates to a consistent format.
    */
select
	u.user_id,
	u.signup_datetime,
	u.promo_signup_flag,
	case
		-- Year at the beginning.
            when replace(replace(
                REGEXP_REPLACE(
                    TRIM(u.signup_datetime), '[[:space:]T].*$', ''
                ),
                '.', '-'), '/', '-'
            ) ~ '^[0-9]{4}-[0-9]{1,2}-[0-9]{1,2}$'
            then TO_DATE(
                replace(replace(
                    REGEXP_REPLACE(
                        TRIM(u.signup_datetime), '[[:space:]T].*$', ''
                    ),
                    '.', '-'), '/', '-'
                ),
                'YYYY-MM-DD'
            )
		-- Four-digit year at the end.
		when replace(replace(
                REGEXP_REPLACE(
                    TRIM(u.signup_datetime), '[[:space:]T].*$', ''
                ),
                '.', '-'), '/', '-'
            ) ~ '^[0-9]{1,2}-[0-9]{1,2}-[0-9]{4}$'
            then TO_DATE(
                replace(replace(
                    REGEXP_REPLACE(
                        TRIM(u.signup_datetime), '[[:space:]T].*$', ''
                    ),
                    '.', '-'), '/', '-'
                ),
                'DD-MM-YYYY'
            )
		-- Two-digit year at the end.
		when replace(replace(
                REGEXP_REPLACE(
                    TRIM(u.signup_datetime), '[[:space:]T].*$', ''
                ),
                '.', '-'), '/', '-'
            ) ~ '^[0-9]{1,2}-[0-9]{1,2}-[0-9]{2}$'
            then TO_DATE(
                replace(replace(
                    REGEXP_REPLACE(
                        TRIM(u.signup_datetime), '[[:space:]T].*$', ''
                    ),
                    '.', '-'), '/', '-'
                ),
                'DD-MM-YY'
            )
		else null
	end::timestamp as signup_ts
from
	cohort_users_raw u
),

events_parsed as (
    /* Preparing event data.
       Standardize dates as in the users_parsed CTE.
    */
select
	e.user_id,
	e.event_type,
	case
		when replace(replace(
                REGEXP_REPLACE(
                    TRIM(e.event_datetime), '[[:space:]T].*$', ''
                ),
                '.', '-'), '/', '-'
            ) ~ '^[0-9]{4}-[0-9]{1,2}-[0-9]{1,2}$'
            then TO_DATE(
                replace(replace(
                    REGEXP_REPLACE(
                        TRIM(e.event_datetime), '[[:space:]T].*$', ''
                    ),
                    '.', '-'), '/', '-'
                ),
                'YYYY-MM-DD'
            )
		when replace(replace(
                REGEXP_REPLACE(
                    TRIM(e.event_datetime), '[[:space:]T].*$', ''
                ),
                '.', '-'), '/', '-'
            ) ~ '^[0-9]{1,2}-[0-9]{1,2}-[0-9]{4}$'
            then TO_DATE(
                replace(replace(
                    REGEXP_REPLACE(
                        TRIM(e.event_datetime), '[[:space:]T].*$', ''
                    ),
                    '.', '-'), '/', '-'
                ),
                'DD-MM-YYYY'
            )
		when replace(replace(
                REGEXP_REPLACE(
                    TRIM(e.event_datetime), '[[:space:]T].*$', ''
                ),
                '.', '-'), '/', '-'
            ) ~ '^[0-9]{1,2}-[0-9]{1,2}-[0-9]{2}$'
            then TO_DATE(
                replace(replace(
                    REGEXP_REPLACE(
                        TRIM(e.event_datetime), '[[:space:]T].*$', ''
                    ),
                    '.', '-'), '/', '-'
                ),
                'DD-MM-YY'
            )
		else null
	end::timestamp as event_ts
from
	cohort_events_raw e
),

user_activity as (
-- Joining users and events.
select
	u.user_id,
	TO_CHAR(u.signup_ts, 'YYYY-MM') as cohort_month,
	u.promo_signup_flag,
	TO_CHAR(e.event_ts, 'YYYY-MM') as activity_month,
	/* 0 = signup month, 1 = the following month.
           EXTRACT retrieves the year / month from a date.
           December 2024 -> January 2025: (2025-2024)*12+1-12=1.
           ::integer converts the result to an integer.
        */
	(
            (extract(year from e.event_ts)
                - extract(year from u.signup_ts)) * 12
            + extract(month from e.event_ts)
            - extract(month from u.signup_ts)
        )::integer as month_offset
from
	users_parsed u
join events_parsed e
        on
	u.user_id = e.user_id
where
	u.signup_ts is not null
	and e.event_ts is not null
	and e.event_type is not null
	and e.event_type <> 'test_event'
)

select
	promo_signup_flag,
	cohort_month,
	month_offset,
	COUNT(distinct user_id) as users_total
from
	user_activity

/* Activity from January through June 2025.
!!!Intentionally DO NOT filter month_offset!!!
*/
where
	activity_month between '2025-01' and '2025-06'
	-- Group the results.
group by
	promo_signup_flag,
	cohort_month,
	month_offset
	-- Sort the results.
order by
	promo_signup_flag,
	cohort_month,
	month_offset;

with users_parsed as (
    /* Підготовка користувачів.
       Нормалізуємо дату до єдиного формату.
    */
select
	u.user_id,
	u.signup_datetime,
	u.promo_signup_flag,
	case
		-- Рік на початку.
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
		-- Чотири цифри року в кінці.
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
		-- Дві цифри року в кінці.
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
    /* Підготовка подій.
       Нормалізуємо дату до єдиного формату аналогічно СТЕ users_parsed.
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
-- Об'єднання користувачів і подій.
select
	u.user_id,
	TO_CHAR(u.signup_ts, 'YYYY-MM') as cohort_month,
	u.promo_signup_flag,
	TO_CHAR(e.event_ts, 'YYYY-MM') as activity_month,
	/* 0 — місяць реєстрації, 1 — наступний місяць.
           EXTRACT дістає рік / місяць з дати.
           грудень 2024 -> січень 2025: (2025-2024)*12+1-12=1.
           ::integer перетворює результат на ціле число.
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

/* Активність із січня по червень 2025.
!!!month_offset спеціально НЕ фільтруємо!!!
*/
where
	activity_month between '2025-01' and '2025-06'
	-- Групуємо.
group by
	promo_signup_flag,
	cohort_month,
	month_offset
	-- Сортуємо.
order by
	promo_signup_flag,
	cohort_month,
	month_offset;

-- Read-only MVP validation queries. Run with a role that cannot modify production data.
-- Parameters use psql variables: :from_date and :to_date.

-- North star: households with at least five completed tasks in each ISO week.
WITH weekly_households AS (
  SELECT
    date_trunc('week', cr.performed_at) AS week,
    ct.household_id,
    COUNT(*) AS completed_tasks
  FROM care_records cr
  JOIN care_tasks ct ON ct.id = cr.task_id
  WHERE cr.type IN ('COMPLETION', 'CORRECTION')
    AND cr.validity = 'VALID'
    AND cr.performed_at >= :'from_date'::timestamptz
    AND cr.performed_at < :'to_date'::timestamptz
  GROUP BY 1, 2
)
SELECT week, COUNT(*) AS collaborating_households
FROM weekly_households
WHERE completed_tasks >= 5
GROUP BY week
ORDER BY week;

-- Families that added a second active member within 24 hours of household creation.
WITH ranked AS (
  SELECT
    h.id AS household_id,
    h.created_at,
    m.joined_at,
    row_number() OVER (PARTITION BY h.id ORDER BY m.joined_at) AS member_number
  FROM households h
  JOIN memberships m ON m.household_id = h.id AND m.status = 'ACTIVE'
  WHERE h.created_at >= :'from_date'::timestamptz
    AND h.created_at < :'to_date'::timestamptz
)
SELECT
  COUNT(DISTINCT household_id) FILTER (
    WHERE member_number = 2 AND joined_at <= created_at + interval '24 hours'
  ) AS invited_within_24h,
  COUNT(DISTINCT household_id) AS created_households
FROM ranked;

-- 14-day active-day and multi-member collaboration distribution.
WITH household_days AS (
  SELECT
    ct.household_id,
    cr.performed_at::date AS active_day,
    COUNT(DISTINCT cr.actor_user_id) AS actors
  FROM care_records cr
  JOIN care_tasks ct ON ct.id = cr.task_id
  WHERE cr.validity = 'VALID'
    AND cr.performed_at >= :'from_date'::timestamptz
    AND cr.performed_at < :'to_date'::timestamptz
  GROUP BY 1, 2
)
SELECT
  household_id,
  COUNT(*) AS active_days,
  COUNT(*) FILTER (WHERE actors >= 2) AS multi_member_days
FROM household_days
GROUP BY household_id
ORDER BY active_days DESC;

-- Fixed-schema product event counts; properties must remain whitelist-only.
SELECT event_name, COUNT(*)
FROM analytics_events
WHERE occurred_at >= :'from_date'::timestamptz
  AND occurred_at < :'to_date'::timestamptz
GROUP BY event_name
ORDER BY event_name;

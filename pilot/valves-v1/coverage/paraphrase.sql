-- On 2026-12-01, classify each valve for inspection. Within half a kilometre of
-- the station, include an active valve if inspected before 2024-12-01. Send
-- unknown histories for human review. Exclude all other valves.
WITH eligible AS (
    SELECT id, last_inspected
    FROM valves
    WHERE (retired_on IS NULL OR retired_on > '2026-12-01')
      AND east_m * east_m + north_m * north_m <= 500 * 500
)
SELECT valves.id, CASE
    WHEN eligible.id IS NULL THEN 'exclude'
    WHEN eligible.last_inspected < '2024-12-01' THEN 'include'
    WHEN eligible.last_inspected IS NULL THEN 'refer'
    ELSE 'exclude' END AS outcome
FROM valves LEFT JOIN eligible USING (id)
ORDER BY valves.id;

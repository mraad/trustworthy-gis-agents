SELECT id, CASE
    WHEN retired_on <= '2026-12-01' THEN 'exclude'
    WHEN east_m * east_m + north_m * north_m > 500 * 500 THEN 'exclude'
    WHEN last_inspected IS NULL THEN 'refer'
    WHEN last_inspected < '2024-12-01' THEN 'include'
    ELSE 'exclude'
END AS outcome
FROM valves
ORDER BY id;

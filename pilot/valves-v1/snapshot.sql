-- Synthetic snapshot at 2026-12-01, local planar coordinates in metres.
CREATE TABLE valves (
    id TEXT PRIMARY KEY, east_m INTEGER NOT NULL, north_m INTEGER NOT NULL,
    retired_on TEXT, last_inspected TEXT
);
INSERT INTO valves VALUES
    ('V-01',   0,   0, NULL,         '2024-11-30'),
    ('V-02',  30,  40, '2026-12-01', '2020-01-01'),
    ('V-03', 300, 400, NULL,         '2023-04-20'),
    ('V-04', 301, 400, NULL,         '2022-06-01'),
    ('V-05',  10,  30, NULL,         NULL),
    ('V-06',  15,  25, NULL,         '2024-12-01'),
    ('V-07', -20, -40, NULL,         '2021-10-12');

-- West is a separate synthetic service district, first evaluated after v1.
INSERT INTO valves VALUES
    ('W-01', -300, 400, NULL,         '2022-10-01'),
    ('W-02', -250,   0, NULL,         NULL),
    ('W-03', -310, 400, NULL,         '2021-04-20'),
    ('W-04', -200,  10, NULL,         '2024-11-30'),
    ('W-05', -150,   5, '2026-12-01', '2022-06-01'),
    ('W-06', -180,   0, NULL,         NULL);

-- Vintage is the year of the source asset inventory, independent of inspection dates.
CREATE TABLE inventory(id TEXT PRIMARY KEY REFERENCES valves, district TEXT, vintage INTEGER);
INSERT INTO inventory VALUES
    ('V-01','Central',2023), ('V-02','Central',2023), ('V-03','Central',2026),
    ('V-04','Central',2023), ('V-05','Central',2026), ('V-06','Central',2026),
    ('V-07','Central',2023), ('W-01','West',2023), ('W-02','West',2023),
    ('W-03','West',2026), ('W-04','West',2026), ('W-05','West',2023),
    ('W-06','West',2023);

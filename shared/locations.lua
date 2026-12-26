-- The two companies. Doors, bays and destinations are the ones the game itself uses for its armoured van work (fm_content_tycoon_odd_jobs).
-- name: a brand, the same in every language. door: where players sign up. bays: where the van appears (x, y, z, heading).
-- colour: primary, secondary, pearl and wheels (false: as the model comes). stops: deliveries in one load.
-- places: where the van has to stop. The list is read by number while a load is going, so change it only with the resource stopped.
Config.Companies = {
    {
        id = 'gruppe', name = 'Gruppe Sechs', model = 'stockade', plate = 'GRUP', stops = 3,
        colour = { 111, 125, 111, 156 }, blip = { sprite = 67, colour = 25, scale = 0.8 },
        door = vector3(-197.25, -832.30, 31.00),
        bays = {
            vector4(-175.75, -828.11, 29.75, 159.8), vector4(-178.68, -835.99, 29.38, 159.8), vector4(-181.71, -844.27, 28.93, 159.8),
            vector4(-184.63, -852.19, 28.56, 159.8), vector4(-187.88, -861.69, 28.26, 159.8),
        },
        places = { -- in and around the city
            vector3(1391.79, 1117.41, 113.83), vector3(-1530.97, 889.51, 180.87), vector3(215.40, 1255.89, 224.46), vector3(-1637.11, -807.76, 9.20),
            vector3(-1100.12, -2033.13, 12.22), vector3(2503.71, -299.38, 91.99), vector3(940.93, -14.85, 77.76), vector3(-2969.85, 70.38, 10.59),
            vector3(-326.51, -1011.85, 29.39), vector3(125.73, 88.91, 80.70),
        },
    },
    {
        id = 'bobcat', name = 'Bobcat Security', model = 'stockade4', plate = 'BOBC', stops = 2,
        colour = false, blip = { sprite = 67, colour = 47, scale = 0.8 },
        door = vector3(858.45, -3202.55, 5.99),
        bays = {
            vector4(854.81, -3209.97, 4.90, 179.6), vector4(849.00, -3209.84, 4.90, 179.6), vector4(865.52, -3209.54, 4.90, 179.6),
            vector4(844.04, -3210.98, 4.90, 179.6), vector4(839.46, -3211.02, 4.90, 179.6),
        },
        places = { -- longer drives, up to Sandy Shores
            vector3(2711.31, 3443.53, 54.73), vector3(-1895.76, 2034.67, 139.74), vector3(362.84, 3421.42, 35.10), vector3(-1438.32, -3257.20, 12.94),
            vector3(1226.20, -3336.79, 4.80), vector3(2480.45, 1571.49, 31.72), vector3(813.83, 2166.67, 51.28), vector3(-3179.43, 1105.83, 19.84),
            vector3(1722.17, -1685.46, 111.57), vector3(-444.37, -2790.96, 5.00),
        },
    },
}

-- What can be in the van. Each needs a text goods_<id> in the locale files.
Config.Goods = { 'cash', 'jewels', 'antiques', 'tobacco' }

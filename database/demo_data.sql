INSERT INTO category (name) VALUES ('Sundae'), ('Kulfi') ON CONFLICT (name) DO NOTHING;

INSERT INTO flavour (name) VALUES
 ('Butterbeer'),('Caramel'),('Honey'),('Mint'),('Lime'),('Treacle'),('Cinnamon'),
 ('Hazelnut'),('Pumpkin Spice'),('Peppermint'),('Fudge'),('Cherry'),('Mango')
ON CONFLICT (name) DO NOTHING;

INSERT INTO ice_cream (name, price, category_id) VALUES
 ('Butterbeer Float',      140, (SELECT id FROM category WHERE name='Cup')),
 ('Golden Snitch Gold',    120, (SELECT id FROM category WHERE name='Cone')),
 ('Polyjuice Potion',      130, (SELECT id FROM category WHERE name='Cup')),
 ('Treacle Tart Sundae',   160, (SELECT id FROM category WHERE name='Sundae')),
 ('Chocolate Frog Crunch', 110, (SELECT id FROM category WHERE name='Cone')),
 ('Pumpkin Pasty Swirl',   125, (SELECT id FROM category WHERE name='Cup')),
 ('Sorting Hat Surprise',  170, (SELECT id FROM category WHERE name='Sundae')),
 ('Patronus Peppermint',   105, (SELECT id FROM category WHERE name='Cone')),
 ('Honeydukes Fudge',      135, (SELECT id FROM category WHERE name='Kulfi')),
 ('Dragon Fire Mango',     115, (SELECT id FROM category WHERE name='Cone'))
ON CONFLICT (name) DO NOTHING;

INSERT INTO ice_cream_flavour (ice_cream_id, flavour_id)
SELECT i.id, f.id
FROM (VALUES
 ('Butterbeer Float','Butterbeer'),('Butterbeer Float','Vanilla'),('Butterbeer Float','Caramel'),
 ('Golden Snitch Gold','Vanilla'),('Golden Snitch Gold','Honey'),('Golden Snitch Gold','Caramel'),
 ('Polyjuice Potion','Mint'),('Polyjuice Potion','Lime'),
 ('Treacle Tart Sundae','Treacle'),('Treacle Tart Sundae','Vanilla'),('Treacle Tart Sundae','Cinnamon'),
 ('Chocolate Frog Crunch','Chocolate'),('Chocolate Frog Crunch','Hazelnut'),('Chocolate Frog Crunch','Caramel'),
 ('Pumpkin Pasty Swirl','Pumpkin Spice'),('Pumpkin Pasty Swirl','Cinnamon'),('Pumpkin Pasty Swirl','Vanilla'),
 ('Sorting Hat Surprise','Strawberry'),('Sorting Hat Surprise','Chocolate'),('Sorting Hat Surprise','Mint'),('Sorting Hat Surprise','Vanilla'),
 ('Patronus Peppermint','Peppermint'),('Patronus Peppermint','Vanilla'),
 ('Honeydukes Fudge','Fudge'),('Honeydukes Fudge','Chocolate'),('Honeydukes Fudge','Honey'),
 ('Dragon Fire Mango','Mango'),('Dragon Fire Mango','Cherry')
) AS v(ic, fl)
JOIN ice_cream i ON i.name = v.ic
JOIN flavour f ON f.name = v.fl
ON CONFLICT DO NOTHING;

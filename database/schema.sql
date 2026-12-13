CREATE TABLE category (
    id SERIAL PRIMARY KEY,
    name VARCHAR(50) UNIQUE NOT NULL
);

CREATE TABLE ice_cream (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) UNIQUE NOT NULL,
    price NUMERIC(8,2),
    category_id INT REFERENCES category(id)
);

CREATE TABLE flavour (
    id SERIAL PRIMARY KEY,
    name VARCHAR(50) UNIQUE NOT NULL
);

CREATE TABLE ice_cream_flavour (
    ice_cream_id INT REFERENCES ice_cream(id) ON DELETE CASCADE,
    flavour_id INT REFERENCES flavour(id) ON DELETE CASCADE,
    PRIMARY KEY (ice_cream_id, flavour_id)
);

INSERT INTO category (name) VALUES ('Cone'), ('Cup');
INSERT INTO flavour (name) VALUES ('Vanilla'), ('Chocolate'), ('Strawberry');
INSERT INTO ice_cream (name, price, category_id) VALUES ('Choco Delight', 80, 1), ('Berry Blast', 90, 2);
INSERT INTO ice_cream_flavour VALUES (1,1), (1,2), (2,1), (2,3);

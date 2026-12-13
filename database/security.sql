-- Run once as the postgres admin:  sudo -u postgres psql -d icecream_db -f database/security.sql
CREATE TABLE IF NOT EXISTS app_user (
    id SERIAL PRIMARY KEY,
    username VARCHAR(30) UNIQUE NOT NULL,
    password_hash VARCHAR(100) NOT NULL,
    role VARCHAR(10) NOT NULL CHECK (role IN ('USER','ADMIN'))
);
CREATE TABLE IF NOT EXISTS customer_order (
    id SERIAL PRIMARY KEY,
    user_id INT NOT NULL REFERENCES app_user(id) ON DELETE CASCADE,
    total NUMERIC(10,2) NOT NULL CHECK (total >= 0),
    status VARCHAR(12) NOT NULL DEFAULT 'NEW' CHECK (status IN ('NEW','PREPARING','DONE','CANCELLED')),
    created_at TIMESTAMP NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS order_item (
    id SERIAL PRIMARY KEY,
    order_id INT NOT NULL REFERENCES customer_order(id) ON DELETE CASCADE,
    ice_cream_name VARCHAR(100) NOT NULL,
    unit_price NUMERIC(8,2) NOT NULL,
    quantity INT NOT NULL CHECK (quantity BETWEEN 1 AND 50)
);
GRANT SELECT, INSERT, UPDATE, DELETE ON app_user, customer_order, order_item TO icecream_app;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO icecream_app;

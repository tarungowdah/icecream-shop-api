-- Run once as the postgres admin:  sudo -u postgres psql -d icecream_db -f database/cancel_migration.sql
ALTER TABLE customer_order DROP CONSTRAINT IF EXISTS customer_order_status_check;
ALTER TABLE customer_order ADD CONSTRAINT customer_order_status_check
    CHECK (status IN ('NEW','PREPARING','DONE','CANCELLED'));

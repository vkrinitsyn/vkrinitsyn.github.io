-- 03-dictionary/write-dict.sql - one dictionary write, for pgbench.
-- A price change: rare in production, measured here on purpose.
\set n random(1, 1000)
BEGIN;
INSERT INTO dictionary (sku, price) VALUES ('sku-' || :n, :n * 100)
  ON CONFLICT (sku) DO UPDATE SET price = excluded.price, changed = now();
END;

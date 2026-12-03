-- PROJ-2
-- A repeatable script, here only to show that it lands the same way a V script
-- does: one include line in the dry run's SQL file, nothing of its body. The
-- branch in sge/src/dbm_log.rs that writes the include line is reached for
-- source_type V, R and P alike - deploy() calls dry_write() whenever
-- self.dry_run, before any of the psql work (shipped).
CREATE OR REPLACE VIEW plan.order_totals AS
  SELECT c.id AS customer_id, c.name, coalesce(sum(o.total), 0) AS total
    FROM plan.customers c
    LEFT JOIN plan.orders o ON o.customer = c.name
   GROUP BY c.id, c.name;

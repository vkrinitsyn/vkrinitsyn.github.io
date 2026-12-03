-- scripts/V1_0__index.sql - a versioned script at the same version as the
-- schema file, for the contrast: this one is gated by the history. Once its
-- recorded checksum matches the file on disk it is not run again, and with
-- checksum=true a file that changed after it ran is a refusal.
create index if not exists orders_total_idx on app.orders (total);

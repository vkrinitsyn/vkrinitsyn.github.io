-- 08-snapshot-data-round-trip, stage 1: rows to have something to extract.
--
-- A snapshot's CSVs are the rows as they are at the moment it is taken, so a
-- round trip has to have rows in it or it proves nothing: a snapshot of two
-- empty tables comes back with two empty CSVs and loads without reading a
-- path at all. The NULL and the quoted comma are there because every
-- PostgreSQL type's CSV form and its NULL handling are covered by an
-- integration test of sge's own (tests/integration-test6.rs), and this
-- directory is about the path rather than the values: if a value is wrong
-- here, that test is the place to look, not this file.
INSERT INTO app.customer (id, name) VALUES
    (1, 'Acme'),
    (2, 'Smith, J.'),
    (3, 'no orders');

INSERT INTO app.order_line (id, customer_id, qty) VALUES
    (10, 1, 5),
    (11, 1, NULL),
    (12, 2, 1);

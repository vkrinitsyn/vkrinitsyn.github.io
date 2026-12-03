-- The base, as a versioned script: the same two tables yaml/base.yaml
-- declares. Written out by hand here, which is the point of the comparison -
-- the declarative half's base is the file itself.
--
-- No guards, deliberately: the two scripts the repository ships for this
-- comparison carry none either, and what that costs is chapter 2.02's.

CREATE SCHEMA IF NOT EXISTS test_schema;

CREATE TABLE test_schema.test_ref_table (
    id serial PRIMARY KEY NOT NULL,
    test varchar(20)
);

CREATE TABLE test_schema.test_table (
    id serial,
    tr int REFERENCES test_schema.test_ref_table
);

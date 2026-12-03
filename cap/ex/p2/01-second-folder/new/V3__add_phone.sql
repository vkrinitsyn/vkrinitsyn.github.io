-- The new folder, first file. Numbered above the inherited folder is highest
-- version so that a human reading both folders sees one sequence; sge does not
-- require that, which is what ../later/V2_5__add_index.sql is for.
alter table users add column phone varchar(40);

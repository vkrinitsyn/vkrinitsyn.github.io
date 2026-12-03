-- PROJ-2
-- The body that actually runs, if somebody puts this in place of the approved
-- one after the approval. Same file name once copied, same version, a
-- different statement - and a plan taken afterwards writes the same include
-- line, so cmp is silent.
--
-- The second statement is destructive on purpose: the point is not that an
-- edit is possible but that the gate cannot distinguish an improvement from
-- this.
ALTER TABLE app.orders ADD COLUMN note text;
DROP TABLE app.orders;

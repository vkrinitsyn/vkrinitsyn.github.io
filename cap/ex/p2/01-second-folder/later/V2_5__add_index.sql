-- Copied into ../new AFTER V3 has run: version 2.5, below a version already
-- applied. The history has not seen this file, so it runs. Out-of-order
-- insertion is accepted by construction - there is no setting for it and
-- nothing to turn off.
create index if not exists users_email_idx on users (email);

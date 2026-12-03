-- The one script this directory offers three ways. It is deliberately dull:
-- the experiment is about where the file came from, so nothing it does may
-- vary with that.
--
-- Its own content checksum is what the history row records beside the
-- script_tag, and the point of the example is that the checksum is the same
-- from all three sources while the tag is not.
create table if not exists three_sources (
    id    int primary key,
    note  text not null
);

insert into three_sources (id, note) values (1, 'one script, three sources')
    on conflict (id) do nothing;

// 03-twice - the two assertions this example rests on, copied verbatim.
//
// Not a test of this directory: nothing here compiles on its own. Each block
// below is a byte copy out of a test that runs in schema_guard's CI, named
// with the file and the lines it came from, so that the claim and the code
// asserting it can be read side by side. Re-run them in a checkout of
// schema_guard:
//
//   cargo test --test e2e_evolve postgres_made_changed_in_place_then_nothing_to_do
//   cargo test --test plan each_table_comes_with_its_changes
//
// Both need the PostgreSQL server binaries: each makes a throwaway cluster of
// its own with initdb on a unix socket (tests/common/mod.rs). Without them the
// test prints that it skipped and passes, which is why schema_guard's CI
// installs the postgresql package before running them.

// ===========================================================================
// schema_guard/tests/e2e_evolve.rs, lines 17-36 and 51-79 - the two schema
// versions, the dry run taken before the third apply, and the test's first
// half. migrate1 is the one-call non-versioned path: connect, one
// transaction, default options, commit, return the number of tables changed.
// Two blocks of the test are elided where they belong to other material; each
// elision says so, and nothing is paraphrased.
// ===========================================================================

const V1: &str = "database:
  - schemaName: public
    tables:
      - table:
          tableName: e2e_items
          columns:
            - column: {name: id, type: int, constraint: {primaryKey: true}}
            - column: {name: name, type: varchar(20)}
";

const V2: &str = "database:
  - schemaName: public
    tables:
      - table:
          tableName: e2e_items
          columns:
            - column: {name: id, type: int, constraint: {primaryKey: true}}
            - column: {name: name, type: varchar(80), index: {name: e2e_items_name_idx}}
            - column: {name: note, type: text}
";

/// what a deploy of `y` would run on the database now: a dry run, rolled back - taken before a
/// deploy that should have nothing to do, and said when it has something
async fn would_run(url: &str, y: &str) -> Vec<String> {
    let (mut client, conn) = tokio_postgres::connect(url, tokio_postgres::NoTls).await.unwrap();
    tokio::spawn(async move { let _ = conn.await; });
    let mut tx = client.transaction().await.unwrap();
    let seen = std::sync::Mutex::new(Vec::new());
    let collect = |sql: Vec<String>| -> Result<(), String> {
        seen.lock().unwrap().extend(sql);
        Ok(())
    };
    schema_guard_tokio::migrate(yaml(y), &mut tx, Some(&collect), "", &schema_guard_tokio::MigrationOptions::default())
        .await.unwrap();
    tx.rollback().await.unwrap();
    seen.into_inner().unwrap()
}

#[tokio::test]
async fn postgres_made_changed_in_place_then_nothing_to_do() {
    let Some(pg) = common::Pg::start("e2e") else {
        eprintln!("skipped: no PostgreSQL installed");
        return;
    };
    let url = pg.url();
    assert!(schema_guard_tokio::migrate1(yaml(V1), &url).await.unwrap() > 0, "version 1 made");
    let c = pg.client().await;
    c.batch_execute("INSERT INTO e2e_items VALUES (1, 'kept')").await.unwrap();
    assert!(schema_guard_tokio::migrate1(yaml(V2), &url).await.unwrap() > 0, "version 2 changed something");
    // ... the widened type, the added column, the added index and the kept
    //     row are checked here ...

    // what the deploy is about to run, said if it runs anything
    let planned = would_run(&url, V2).await;
    let again = schema_guard_tokio::migrate1(yaml(V2), &url).await.unwrap();
    assert_eq!(again, 0, "version 2 again: nothing to do - its dry run before it: {:?}", planned);

    // ... then an encrypted column, which is not this example's ...
}

// ===========================================================================
// schema_guard/tests/plan.rs, lines 21-84, whole and unelided - a dry run per
// table: public.n created, public.t changed, public.same as it is. The third
// is this example's: no Changes at all, rather than an empty set.
// ===========================================================================

/// what a callback was handed: each table's schema.table, its changes, its SQL's parts
type Seen = Mutex<Vec<(Option<String>, Option<Changes>, usize)>>;

/// [dry-run] a table created: its columns, index, grant, trigger, comment and rows; a
/// table there already: a column added, one widened and its NOT NULL dropped, its owner
/// and primary key; a table as it is: no changes. Nothing reaches the database
#[tokio::test]
async fn each_table_comes_with_its_changes() {
    let Some(pg) = Pg::start("plan") else { return };
    let mut c = pg.client().await;
    c.batch_execute("CREATE TABLE public.t (id int primary key, name varchar(10) not null);\n\
        CREATE TABLE public.same (id int primary key);").await.unwrap();
    let mut tx = c.transaction().await.unwrap();
    let mut dbc = load_info_schema("postgres", &mut tx).await.unwrap();
    let seen: Seen = Mutex::new(vec![]);
    let callback = |sql: Vec<String>, table: Option<&str>, changes: Option<&Changes>| {
        seen.lock().unwrap().push((table.map(String::from), changes.cloned(), sql.len()));
        Ok(())
    };
    let public = "public".to_string();
    let opt = MigrationOptions { with_index_drop: true, ..Default::default() };

    let created = table("n", "description: a new one\ncolumns:\n\
        \x20 - column: {name: id, type: int, constraint: {primaryKey: true}}\n\
        \x20 - column: {name: ref, type: int, index: {name: n_ref}}\n\
        triggers:\n  - trigger: {name: n_trg, event: before update, when: for each row, proc: f()}\n\
        grant:\n  - select: report\n\
        data:\n  - ['1', '2']\n  - ['2', '3']\n");
    assert!(!created.deploy_plan_pg(&mut dbc, &mut tx, &public, "S1.yaml", Some(&callback), &opt).await.unwrap());
    let changed = table("t", "owner: someone\ncolumns:\n\
        \x20 - column: {name: id, type: int, constraint: {primaryKey: true}}\n\
        \x20 - column: {name: name, type: varchar(20)}\n\
        \x20 - column: {name: email, type: text, constraint: {primaryKey: true}}\n");
    assert!(!changed.deploy_plan_pg(&mut dbc, &mut tx, &public, "S1.yaml", Some(&callback), &opt).await.unwrap());
    let same = table("same", "columns:\n  - column: {name: id, type: int, constraint: {primaryKey: true}}\n");
    assert!(!same.deploy_plan_pg(&mut dbc, &mut tx, &public, "S1.yaml", Some(&callback), &opt).await.unwrap());

    let seen = seen.into_inner().unwrap();
    assert_eq!(seen.len(), 3, "{:?}", seen);
    assert_eq!(seen[0], (Some("public.n".into()), Some(Changes {
        create: true, columns: vec!["id".into(), "ref".into()], indexes: vec!["n_ref".into()],
        grants: vec!["report".into()], triggers: vec!["n_trg".into()], comment: true, rows: 2, ..Default::default()
    }), 5));
    assert_eq!(seen[1], (Some("public.t".into()), Some(Changes {
        columns: vec!["email".into()], altered: vec!["name".into()], primary_key: true, owner: true, ..Default::default()
    }), 5));
    assert_eq!(seen[2], (Some("public.same".into()), None, 5));

    // without _plan: the SQL alone
    let parts: Mutex<Vec<usize>> = Mutex::new(vec![]);
    let sql_only = |sql: Vec<String>| {
        parts.lock().unwrap().push(sql.len());
        Ok(())
    };
    let other = table("o", "columns:\n  - column: {name: id, type: int}\n");
    assert!(!other.deploy_pg(&mut dbc, &mut tx, &public, "S1.yaml", Some(&sql_only), &opt).await.unwrap());
    assert!(other.deploy_fk_pg(&parse_yaml_schema(YamlLoader::load_from_str("database: []").unwrap().remove(0), "S1.yaml").unwrap(),
        &mut dbc, &mut tx, &public, false, "S1.yaml", Some(&sql_only)).await.is_ok());
    assert_eq!(parts.into_inner().unwrap(), vec![5, 1]);

    // the dry run ran nothing
    let n: i64 = tx.query_one("select count(*) from pg_tables where tablename in ('n', 'o')", &[]).await.unwrap().get(0);
    assert_eq!(n, 0);
}

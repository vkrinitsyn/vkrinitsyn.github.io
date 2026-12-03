// 15-held-back: the tests this directory is lifted from, copied verbatim.
//
// They are not compiled here. This file is a copy so that the example can be
// read without a checkout of rppd, and so that a reader can see exactly what
// is asserted rather than take this directory's word for it.
//
// 1. rppd/rppd/src/rd_config_cov_test.rs
//    a_row_of_a_runtime_not_here_is_held_back_with_its_reason
//    Against a REAL PostgreSQL (cov_cluster.rs `Pg::start`, which skips when
//    PG_BIN names no install). Run in CI by rppd's e2e workflow, where
//    PG_BIN is set from the C extension step and the command is
//    `cargo test -p rppd --features monty --no-fail-fast`
//    (rppd/.github/workflows/e2e.yml): on every push, every pull request and
//    daily at 08:20. rppd's ci.yml runs the same file with no PostgreSQL, so
//    this test skips there.
//
// 2. rppd/rppd/src/engine.rs, its whole test module: the `row` fixture, the
//    master's role by runtime, the column's own words, and the same test
//    name again with no database - which is where the RPPD-E175 branch is
//    asserted, under ci.yml's matrix entry that builds no runtime at all.
//
// Copied 2026-12-02 from rppd at version.md line 1 = rppd 0.2.22.

// ------------------------------------------------------------------------
// 1. rppd/rppd/src/rd_config_cov_test.rs, lines 333-390
// ------------------------------------------------------------------------

/// [monty] a row whose runtime is not built here, or is no runtime at all, is held back: not
/// loaded, its reason in rppd_function.error; set to CPython it loads, and the reason goes
#[cfg(not(feature = "lib-embedded"))]
#[tokio::test(flavor = "multi_thread", worker_threads = 2)]
async fn a_row_of_a_runtime_not_here_is_held_back_with_its_reason() {
    let _etcd = crate::cov_lock::ETCD_LOCK.lock().await;
    let Some(pg) = Pg::start("runtime") else { return };
    let cl = node(&pg, "rppd_rt1", free_port()).await;
    let db = cl.db();
    let schema = "rppd_rt1";
    add_fn(&db, schema, 1, "def f():\n    return 1\n", "").await;
    add_fn(&db, schema, 2, "def g():\n    return 2\n", "").await;
    add_fn(&db, schema, 3, "def h():\n    return 3\n", "").await;
    let set = |id: i32, runtime: &str| format!("update {}.rppd_function set runtime = '{}' where id = {}", schema, runtime, id);
    sqlx::query(sqlx::AssertSqlSafe(set(2, "RustSandbox"))).execute(&db).await.unwrap();
    sqlx::query(sqlx::AssertSqlSafe(set(3, "Lua"))).execute(&db).await.unwrap();
    cl.reload_fs(&None).await.expect("functions");
    let error = |id: i32| {
        let db = db.clone();
        async move {
            sqlx::query_scalar::<_, Option<String>>(sqlx::AssertSqlSafe(format!("select error from {}.rppd_function where id = {}", schema, id)))
                .fetch_one(&db).await.unwrap()
        }
    };
    {
        let fns = cl.fns.read().await;
        assert_eq!(fns.contains_key(&1), cfg!(feature = "python"), "CPython runs where the python feature is");
        assert_eq!(fns.contains_key(&2), cfg!(feature = "monty"), "the sandbox where the monty feature is");
        assert!(!fns.contains_key(&3), "no such runtime: held back everywhere");
    }
    if cfg!(feature = "monty") {
        assert_eq!(error(2).await, None, "loaded: no reason");
    } else {
        assert!(error(2).await.unwrap_or_default().starts_with("RPPD-E175"), "the sandbox is not built in");
    }
    assert!(error(3).await.unwrap_or_default().starts_with("RPPD-E176"), "no such runtime");
    // a deploy's own reason is never cleared by rppd
    sqlx::query(sqlx::AssertSqlSafe(format!("update {}.rppd_function set error = 'the deploy: schema 3.1 missing' where id = 1", schema)))
        .execute(&db).await.unwrap();
    // set to CPython, the held-back row loads where CPython is built, and rppd's reason goes
    sqlx::query(sqlx::AssertSqlSafe(set(2, "CPython"))).execute(&db).await.unwrap();
    cl.reload_fs(&None).await.expect("functions");
    if cfg!(feature = "python") {
        assert!(cl.fns.read().await.contains_key(&2));
        assert_eq!(error(2).await, None, "its held-back reason cleared");
    }
    // held back or loaded, a deploy's reason is the deploy's: never overwritten, never cleared
    assert_eq!(error(1).await.as_deref(), Some("the deploy: schema 3.1 missing"), "not rppd's to write or clear");
    // one writer, the master: a node that is not writes no reason (nodes of different builds
    // would flip it through the table's trigger)
    cl.master.store(false, Ordering::Relaxed);
    sqlx::query(sqlx::AssertSqlSafe(set(2, "Lua"))).execute(&db).await.unwrap();
    cl.reload_fs(&None).await.expect("functions");
    assert!(!cl.fns.read().await.contains_key(&2), "held back here all the same");
    assert!(!error(2).await.unwrap_or_default().starts_with("RPPD-E176"), "but its reason is the master's to write");
    cl.master.store(true, Ordering::Relaxed);
    cl.stop().await;
}

// ------------------------------------------------------------------------
// 2. rppd/rppd/src/engine.rs, lines 179-222
// ------------------------------------------------------------------------


    fn row(runtime: &str) -> RpFn {
        RpFn { id: 9, code: String::new(), checksum: String::new(), schema_table: "public.t".into(), topic: String::new(),
            queue: true, cleanup_logs_min: 0, priority: 1, fn_logging: false, verbose_debug: false, secret_names: None,
            breaker_fails: 0, breaker_slow_ms: 0, breaker_open_sec: 30, breaker_open_max_sec: 900, max_attempts: 0,
            notify_q: None, dlq: None, max_parallel: 0, min_parallel: 1, target_ms: 0, rate_per_sec: 0, burst: 1,
            max_backlog: 0, test_level: None, test_timestamp: None, runtime: runtime.into() }
    }

    /// [monty] the master's role goes to a live peer with every runtime the functions ask for
    #[test]
    fn the_master_role_goes_to_a_live_peer_with_the_runtimes() {
        let peers = [(2, Some("CPython".to_string()), true), (3, Some("CPython, RustSandbox".to_string()), false),
            (4, Some("CPython,RustSandbox".to_string()), true), (5, None, true)];
        assert_eq!(defer_to(&["RustSandbox"], &peers), Some(4), "live, and has it");
        assert_eq!(defer_to(&[], &peers), None, "nothing missing: this node may take it");
        assert_eq!(defer_to(&["RustSandbox"], &peers[..2]), None, "none live has it: this node takes it all the same");
        assert_eq!(defer_to(&["Lua"], &peers), None);
        assert_eq!(runtimes_here().split(',').filter(|r| !r.is_empty()).count(),
            [cfg!(feature = "python"), cfg!(feature = "monty")].iter().filter(|b| **b).count());
    }

    #[test]
    fn the_column_names_the_runtime_exactly() {
        assert_eq!(Runtime::of("CPython"), Some(Runtime::CPython));
        assert_eq!(Runtime::of("RustSandbox"), Some(Runtime::RustSandbox));
        assert_eq!(Runtime::of("cpython"), None, "the column's own words, not a guess");
        assert_eq!(Runtime::of(""), None);
        for rt in [Runtime::CPython, Runtime::RustSandbox] {
            assert_eq!(Runtime::of(rt.name()), Some(rt));
        }
    }

    /// a row is held back when its runtime is unknown or not in this build, with the reason
    #[test]
    fn a_row_of_a_runtime_not_here_is_held_back_with_its_reason() {
        let unknown = held_back(&row("Lua")).expect("an unknown runtime");
        assert!(unknown.starts_with("RPPD-E176") && unknown.contains("Lua") && unknown.contains(Runtime::NAMES), "{}", unknown);
        match held_back(&row("RustSandbox")) {
            Some(why) => assert!(!cfg!(feature = "monty") && why.starts_with("RPPD-E175") && why.contains("RustSandbox"), "{}", why),
            None => assert!(cfg!(feature = "monty"), "the sandbox runs where the monty feature is"),
        }
        assert_eq!(held_back(&row("CPython")).is_none(), cfg!(feature = "python"), "CPython: with the python feature");
    }

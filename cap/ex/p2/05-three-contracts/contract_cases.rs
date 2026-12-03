// 05-three-contracts/contract_cases.rs
//
// VERBATIM COPY of two unit tests from `sge/src/dbm_log.rs`, with the scratch
// helper they both call. Nothing here is this book's: it is pasted so that the
// three mutability contracts can be read as assertions rather than as prose,
// and it is not compiled in this directory - it compiles where it came from.
//
// Both are plain `cargo test` tests with no database. `cargo test` runs them on
// every push (sge/.github/workflows/coverage.yml), so they are **tested**.
//
//   cargo test --lib a_changed_version_script_is_refused_only_with_checksum_on
//   cargo test --lib the_single_transaction_comment_is_read_from_the_head_of_a_script
//
// The first one is the whole V and P contract in five lines: unchanged is not
// run again, changed with the check off is passed over - not run - and changed
// with the check on is SGE-E305. The second is the opt-out reader, and the
// reason it is only ever consulted for a V file is the caller, at dbm_log.rs
// line 380: `if self.source_type == 'V'`.

    /// [checksum] a version script that changed since it ran is refused with
    /// checksum=true and passed over without; one unchanged is not run again
    #[tokio::test]
    async fn a_changed_version_script_is_refused_only_with_checksum_on() {
        let d = scratch("checksum");
        fs::write(format!("{}V1__a.sql", d), "select 1;").unwrap();
        let off = ConfigMap::of(&[("source_dir", &d)]);
        let on = ConfigMap::of(&[("source_dir", &d), ("checksum", "true")]);
        let sl = StatementLog::new(&off).instance('V', "1", &d, &"V1__a.sql".into());
        assert_eq!(sl.size, 9);
        let mut logs = LogSchemaType::new();
        logs.insert("V1".into(), ("V1__a.sql".into(), sl.checksum.clone()));
        assert_eq!(sl.deploy(&logs, &on, None, &mut None, true, &log()).await, Ok(0), "unchanged: not run");
        logs.insert("V1".into(), ("V1__a.sql".into(), "another".into()));
        assert_eq!(sl.deploy(&logs, &off, None, &mut None, true, &log()).await, Ok(0), "changed, checksum off");
        let e = sl.deploy(&logs, &on, None, &mut None, true, &log()).await.unwrap_err();
        assert!(e.starts_with("SGE-E305 "), "{}", e);
        let _ = fs::remove_dir_all(d);
    }

    /// [tx] the `--single-transaction=` comment a script may open with: read up to
    /// the first SQL line; a value that is not `false`, or none, means true
    #[test]
    fn the_single_transaction_comment_is_read_from_the_head_of_a_script() {
        let d = scratch("single");
        let single = |name: &str, body: &[u8]| {
            let f = format!("{}{}", d, name);
            fs::write(&f, body).unwrap();
            find_single_transaction(&f)
        };
        assert!(!single("end.sql", b"-- --single-transaction=false\nselect 1;\n"));
        assert!(!single("mid.sql", b"-- --single-transaction=false, for the copy below\nselect 1;\n"));
        assert!(single("short.sql", b"-- --single-transaction=no\nselect 1;\n"));
        assert!(single("sql.sql", b"select id from some_long_table_name;\n"));
        assert!(single("binary.sql", b"-- a header comment line\n\xff\xfe not text\n"));
        assert!(single("none.sql", b""));
        assert!(find_single_transaction(&format!("{}missing.sql", d)));
        let _ = fs::remove_dir_all(d);
    }

    /// a scratch directory of the test's own, with `/` at the end as source_dir has it
    fn scratch(name: &str) -> String {
        let d = std::env::temp_dir().join(format!("sge-log-test-{}-{}", name, std::process::id()));
        let _ = fs::remove_dir_all(&d);
        fs::create_dir_all(&d).unwrap();
        format!("{}/", d.display())
    }

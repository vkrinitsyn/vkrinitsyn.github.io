// 02-checksum: the comparison that decides whether a script runs again, and
// the digest it compares.
//
// A VERBATIM copy of two test functions from sge/src/dbm_log.rs. This file is
// here to be read beside the README's table, and is not a second test: the
// running copy is in the product tree, and `cargo test` runs it
// (sge/.github/workflows/coverage.yml, every push). Nothing here was re-run
// for the book, so no pass or fail transcript is shown.
//
// Copied from:
//   sge/src/dbm_log.rs, mod tests
//     a_changed_version_script_is_refused_only_with_checksum_on
//     a_script_checksum_is_the_base64_md5_of_its_bytes
//
// WHAT THESE TWO COVER, of the five-row table in the README:
//
//   row 2  checksum equal                 -> skipped        asserted, "unchanged: not run"
//   row 3  differs, --checksum on         -> SGE-E305       asserted
//   row 4  differs, --checksum=no         -> skipped        asserted
//
// WHAT THEY DO NOT COVER:
//
//   row 1  no row                         -> runs           needs psql
//   row 5  recorded checksum cleared      -> as row 3       no test anywhere
//          the whole R column                               no test anywhere
//
// Which is why decision.sh exists, and why it has no output: rows 1 and 5 and
// the R column need a database, and this machine has none.
//
// The second test is the interesting one for the chapter's argument. The four
// digests in it are pinned deliberately, to Python's hashlib, so that
// changing the MD5 crate cannot make every applied script read as modified.
// An identity check has to be stable across its own implementation or it is
// not an identity check.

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

/// [md5] the checksum sge_history keeps for a script: base64 of its MD5 digest,
/// read BUFFER_SIZE bytes at a time. Pinned to Python's hashlib, so the MD5
/// crate can change without every applied script reading as modified
#[test]
fn a_script_checksum_is_the_base64_md5_of_its_bytes() {
    let block: Vec<u8> = (0..=255u8).collect();
    for (data, want) in [
        (b"".to_vec(), "1B2M2Y8AsgTpgAmY7PhCfg=="),
        (b"select 1;\n".to_vec(), "BkL3/eWtxebpRk2UNMGIew=="),
        (block.repeat(8), "FXapTWyzNN0SbLHCfxng8g=="), // exactly two buffers
        (block.repeat(9), "E2ZUZ2tK7X7V3//4rVjvNg=="), // two and a part
    ] {
        assert_eq!(hash_md5(&mut data.as_slice()), want, "{} bytes", data.len());
    }
}

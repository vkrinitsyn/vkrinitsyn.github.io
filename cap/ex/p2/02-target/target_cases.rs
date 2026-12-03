// 02-target: a target filters the scan, not the run.
//
// A VERBATIM copy of two test functions from sge/src/dbm_files.rs. This file
// is here to be read beside the README, and is not a second test: the running
// copy is in the product tree, and `cargo test` runs it
// (sge/.github/workflows/coverage.yml, every push). Nothing here was re-run
// for the book, so no pass or fail transcript is shown.
//
// Copied from:
//   sge/src/dbm_files.rs, mod tests
//     a_target_and_no_recursion_narrow_what_is_loaded
//     flyway_file_names_parse        (the `upto` half is the one that matters
//                                     here; the whole function is kept so the
//                                     copy is verbatim)
//
// The two assertions to read:
//
//   fm.versions holds only the files at or below the target. Not a set with
//   skip flags on it - the files past the target are simply not in the map,
//   because parse_type returned None while the directory was being read.
//
//   R__view.sql survives a target of 1.0.0. Its version is the empty string,
//   which semver_parse reads as 0.0.0, and 0.0.0 is below every target.

/// [target] scripts past the target are not loaded; non-recursive stays at the top
#[test]
fn a_target_and_no_recursion_narrow_what_is_loaded() {
    let d = scripts("target", &[("V1_1__init.sql", "select 1;"), ("nested/V1__n.sql", "select 1;"),
        ("V2__more.sql", "select 2;")]);
    let fm = load_all(&ConfigMap::of(&[("source_dir", &d), ("target", "1.1")]), &log()).unwrap();
    assert_eq!(fm.versions.values().cloned().collect::<Vec<_>>(), ["nested/V1__n.sql", "V1_1__init.sql"]);
    let fm = load_all(&ConfigMap::of(&[("source_dir", &d), ("source_recur", "false")]), &log()).unwrap();
    assert_eq!(fm.versions.values().cloned().collect::<Vec<_>>(), ["V1_1__init.sql", "V2__more.sql"]);
    let _ = fs::remove_dir_all(d);
}

/// [flyway] Flyway's own file names: `V1_2__init.sql` is version 1.2, and the
/// unversioned repeatable `R__view.sql` version 0 - which a target never filters out
#[test]
fn flyway_file_names_parse() {
    let v = |f: &FileFilter, name: &str, pos: usize| f.parse_type(&name.to_string(), pos).unwrap().map(|(v, _)| v);
    let any = FileFilter { filter: None, file_type: ".sql".into() };
    assert_eq!(v(&any, "V1_2__init.sql", 0), Some(Version::new(1, 2, 0)));
    assert_eq!(v(&any, "V3__more.sql", 0), Some(Version::new(3, 0, 0)));
    assert_eq!(v(&any, "R__view.sql", 0), Some(Version::new(0, 0, 0)));
    assert_eq!(v(&any, "sql/R__view.sql", 4), Some(Version::new(0, 0, 0)), "in a directory");
    let upto = FileFilter { filter: Some(Version::new(1, 0, 0)), file_type: ".sql".into() };
    assert_eq!(v(&upto, "V1_2__init.sql", 0), None, "past the target");
    assert_eq!(v(&upto, "R__view.sql", 0), Some(Version::new(0, 0, 0)));
    assert_eq!(semver_parse("").unwrap(), Version::new(0, 0, 0));
    assert!(semver_parse("x.y").is_err(), "a version that is not one is still an error");
}

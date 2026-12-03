// 02-names: the file-name grammar, as the product's own tests assert it.
//
// A VERBATIM copy of four test functions from sge/src/dbm_files.rs. This file
// is here to be read beside the README's table, and is not a second test: the
// running copy is the one in the product tree, and `cargo test` is what runs
// it (sge/.github/workflows/coverage.yml, on every push; and again inside
// sge/.github/workflows/e2e.yml). Nothing here was re-run for the book, so no
// pass or fail transcript is shown anywhere in this directory.
//
// Copied from:
//   sge/src/dbm_files.rs, mod tests
//     flyway_file_names_parse
//     a_directory_is_read_by_each_scripts_letter
//     a_script_without_a_version_fails_the_load
//     a_version_compares_by_its_number
//
// The helpers these call - `scripts()`, `log()`, `SCHEMA`, `FileFilter`,
// `load_all`, `semver_parse` - are in the same module and the same file.
//
// Three rows of the README's table have NO assertion here, or anywhere in the
// tree: an uppercase `.SQL` on a versioned script, an `S` file written `.yml`,
// and `After_Each.SQL` being passed over. Those three are derived from the
// code, and the README says which lines.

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

/// [files] a directory read as sge reads it: each script by its first letter,
/// sub-directories too; files of no kind passed over, and an S file without a
/// `database` list ignored
#[test]
fn a_directory_is_read_by_each_scripts_letter() {
    let d = scripts("letters", &[
        ("P1__pre.sql", "select 1;"),
        ("V1_1__init.sql", "select 1;"),
        ("nested/V2__more.sql", "select 2;"),
        ("R__view.sql", "select 3;"),
        ("after.sql", "select 4;"),
        ("After_Each.sql", "select 5;"),
        ("about.txt", "not a script"),
        ("README.md", "not a script"),
        ("S1__schema.yaml", SCHEMA),
        ("S2__empty.yaml", "{}\n"),
    ]);
    let fm = load_all(&ConfigMap::of(&[("source_dir", d.trim_end_matches('/'))]), &log()).unwrap();
    let names = |m: &VersionTableMap| m.values().cloned().collect::<Vec<_>>();
    assert_eq!(names(&fm.pre), ["P1__pre.sql"]);
    assert_eq!(names(&fm.versions), ["V1_1__init.sql", "nested/V2__more.sql"]);
    assert_eq!(names(&fm.re_runnable), ["R__view.sql"]);
    assert_eq!(fm.after.get("after"), Some(&"after.sql".to_string()));
    assert_eq!(fm.after.get("after_each"), Some(&"After_Each.sql".to_string()));
    assert_eq!(fm.schemas.values().map(|(f, _)| f.clone()).collect::<Vec<_>>(), ["S1__schema.yaml"]);
    let all: Vec<String> = fm.all_versions().iter().map(|v| v.to_string()).collect();
    assert_eq!(all, ["", "1", "1.1", "2"]);
    // the primary key of a table as the S files up to a version define it
    let v1 = FileVersion::new(Version::new(1, 0, 0), "1".into());
    let v0 = FileVersion::new(Version::new(0, 9, 0), "0.9".into());
    let pk = fm._pks(&"app".to_string(), &"users".to_string(), &v1);
    assert_eq!(pk.into_iter().collect::<Vec<_>>(), ["id"]);
    assert!(fm._pks(&"app".to_string(), &"users".to_string(), &v0).is_empty());
    assert!(fm._pks(&"app".to_string(), &"nobody".to_string(), &v1).is_empty());
    let _ = fs::remove_dir_all(d);
}

/// [files] a script with no version in its name, or a directory that is not
/// there, fails the load
#[test]
fn a_script_without_a_version_fails_the_load() {
    let d = scripts("noversion", &[("Vfirst.sql", "select 1;")]);
    let e = load_all(&ConfigMap::of(&[("source_dir", &d)]), &log()).err().unwrap();
    assert!(e.starts_with("SGE-E203 "), "{}", e);
    let _ = fs::remove_dir_all(&d);
    let e = load_all(&ConfigMap::of(&[("source_dir", &d)]), &log()).err().unwrap();
    assert!(e.starts_with("SGE-E202 "), "{}", e);
}

/// a version is equal by its number however it is written, and written as it was
#[test]
fn a_version_compares_by_its_number() {
    let a = FileVersion::new(Version::new(1, 0, 0), "1".into());
    let b = FileVersion::new(Version::new(1, 0, 0), "1.0".into());
    assert_eq!(a, b);
    assert!(a < FileVersion::new(Version::new(1, 1, 0), "1.1".into()));
    assert_eq!(serde_json::to_string(&b).unwrap(), "\"1.0\"");
}

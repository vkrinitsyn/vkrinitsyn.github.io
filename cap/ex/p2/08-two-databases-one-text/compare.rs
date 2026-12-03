// 08-two-databases-one-text - the cross-database compare, which is a library
// call and not a command.
//
// NOT RUN for the book: the authoring machine has no PostgreSQL and no Rust
// build of sge, so nothing in this directory shows output. What IS evidence is
// sge/src/lib.rs, a_snapshot_text_compares, which does exactly this against a
// throwaway PostgreSQL in CI; README.md quotes its four assertions.
//
// Where to put it. Two ways, both one file:
//
//   1. copy this file to sge/examples/compare.rs and run
//        cargo run --example compare --features postgres -- \
//          <url one> <url two> [schema.table to skip ...]
//      sge/examples/ holds walkthrough directories and no .rs file, so cargo
//      picks this up as an example of its own and nothing else moves.
//
//   2. or a crate of your own with
//        schema_guard = { version = "2.6.0", default-features = false,
//                         features = ["postgres"] }
//      which is how sge's own Cargo.toml says a library user takes it: the
//      command line is the binary's alone, so clap stays out.
//
// The crate is `schema_guard` and its library is named `sge`.
//
// The URLs are PostgreSQL's own, either spelling ConfigMap accepts:
//   postgres://user:password@host:5432/dbname
//   "host=localhost port=5432 user=postgres dbname=one"

use sge::dbm_cfg::ConfigMap;
use sge::snapshot_text;

fn cfg(url: &str) -> ConfigMap {
    let mut c = ConfigMap::load("").expect("an empty config");
    // db_url is parsed into db_host, db_port, db_user, db_name and the
    // password; anything already set, the environment included, wins over it
    c.insert(&"db_url".to_string(), url);
    c
}

#[tokio::main]
async fn main() -> Result<(), String> {
    let mut args = std::env::args().skip(1);
    let (one, two) = match (args.next(), args.next()) {
        (Some(a), Some(b)) => (a, b),
        _ => {
            eprintln!("compare <url one> <url two> [schema.table to skip ...]");
            std::process::exit(2);
        }
    };
    // the skip list: SCHEMA-QUALIFIED names, each dropped from that database's
    // text. It is one list for both, so a database's own bookkeeping table is
    // named here whether or not the other database has one of that name
    let skip: Vec<String> = args.collect();

    // no logger wanted: snapshot_text takes one, and a discarding root keeps
    // the two texts the only thing on the output
    let log = slog::Logger::root(slog::Discard, slog::o!());

    let a = snapshot_text(cfg(&one), &skip, &log).await?;
    let b = snapshot_text(cfg(&two), &skip, &log).await?;

    // What makes the comparison possible at all, and none of it is this
    // program's doing - all three are in load_schema_of, under `skip`:
    //   schemas sorted by name, so the order they were created in is gone
    //   tables sorted by name within each schema, the same
    //   the tables `skip` names dropped
    // and one more in the same call: the comparison form leaves the `source:`
    // line empty, so two servers of different major versions still give texts
    // that can be set side by side.
    if a == b {
        println!("same");
    } else {
        println!("differ");
        // the diff itself is the caller's. A line-by-line one is enough here
        // because both texts are sorted: the same object is on the same line
        // unless something about it changed
        let (mut la, mut lb) = (a.lines(), b.lines());
        let mut n = 0;
        loop {
            match (la.next(), lb.next()) {
                (None, None) => break,
                (x, y) if x == y => {}
                (x, y) => {
                    n += 1;
                    println!("{:>5} - {}", n, x.unwrap_or("(end)"));
                    println!("{:>5} + {}", "", y.unwrap_or("(end)"));
                }
            }
        }
    }

    // The other entry point, for the same job on the other question:
    //   sge::plan_text(cfg, &log)
    // what `sge plan` prints, returned - what a migration WOULD do to each
    // database, rather than what each database holds. It needs the scripts, so
    // set source_dir (or the git or zip options) on the ConfigMap first, and
    // give both databases the same ones. The cluster's own check runs both.
    Ok(())
}

//! One answer, in time: a wrong password and an unknown name cost the same.
//!
//! A model of the chapter's timing decoy, not signon's code. Passwords are
//! hashed with argon2id at the `argon2` crate's defaults (`Argon2::default()`),
//! a fresh random salt each, kept as a PHC string. A sign-in for a name that
//! has no account still runs one verification - against a hash computed once
//! at start-up from a random value and never matched - so it does the same
//! work as a wrong password on a real account.

use argon2::password_hash::rand_core::{OsRng, RngCore};
use argon2::password_hash::SaltString;
use argon2::{Argon2, PasswordHash, PasswordHasher, PasswordVerifier};
use std::collections::HashMap;
use std::time::Instant;

fn hash(password: &str) -> String {
    let salt = SaltString::generate(&mut OsRng);
    Argon2::default()
        .hash_password(password.as_bytes(), &salt)
        .expect("hash")
        .to_string()
}

fn verify(password: &str, phc: &str) -> bool {
    match PasswordHash::new(phc) {
        Ok(parsed) => Argon2::default()
            .verify_password(password.as_bytes(), &parsed)
            .is_ok(),
        Err(_) => false,
    }
}

/// The PHC string with its parameter field, salt and hash cut: the chapter
/// prints no cost parameter, because they are the dependency's.
fn shape(phc: &str) -> String {
    let parts: Vec<&str> = phc.split('$').collect();
    format!("${}${}$[parameters cut]$[salt, {} chars]$[hash, {} chars]",
        parts[1], parts[2], parts[4].len(), parts[5].len())
}

fn main() {
    // the decoy: one hash per process, of a random value nobody knows
    let mut secret = [0u8; 32];
    OsRng.fill_bytes(&mut secret);
    let decoy = hash(&secret.iter().map(|b| format!("{b:02x}")).collect::<String>());

    let mut accounts: HashMap<&str, String> = HashMap::new();
    let stored = hash("correct horse battery staple");
    accounts.insert("ann@example.com", stored.clone());

    println!("stored:          {}", shape(&stored));
    println!("same password, hashed again, same string: {}",
        hash("correct horse battery staple") == stored);
    println!();

    // a sign-in: the account's hash if there is one, the decoy if not
    let sign_in = |name: &str, password: &str| -> bool {
        match accounts.get(name) {
            Some(phc) => verify(password, phc),
            None => {
                let _ = verify(password, &decoy);
                false
            }
        }
    };

    let cases = [
        ("the right password", "ann@example.com", "correct horse battery staple"),
        ("a wrong password", "ann@example.com", "correct horse battery stapler"),
        ("a name with no account", "bob@example.com", "correct horse battery staple"),
    ];
    const RUNS: usize = 51;
    let _ = sign_in("ann@example.com", "warm-up");
    println!("{:<24} {:>8}  {:>12}  {:>14}", "sign-in", "answer", "median, ms", "range, ms");
    for (label, name, password) in cases {
        let mut times = Vec::with_capacity(RUNS);
        let mut answer = false;
        for _ in 0..RUNS {
            let t = Instant::now();
            answer = sign_in(name, password);
            times.push(t.elapsed().as_secs_f64() * 1000.0);
        }
        times.sort_by(|a, b| a.partial_cmp(b).unwrap());
        println!("{:<24} {:>8}  {:>12.1}  {:>5.1} to {:.1}",
            label, if answer { "in" } else { "refused" },
            times[RUNS / 2], times[0], times[RUNS - 1]);
    }
}

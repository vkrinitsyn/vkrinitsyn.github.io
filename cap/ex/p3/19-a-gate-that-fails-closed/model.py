"""A release that is built, gated and published only when every step passes.

A model of the argument of chapter 3.19, with its own names, versions and
findings. It has no build, no scanner, no network and no registry. Four rules
are modelled, each as the chapter states it:

- every binary gets a bill of materials at the build, and a component that
  names no license stops the build;
- the gate is three checks, and each runs whatever the others found;
- a check that cannot run fails the gate rather than passing it;
- the release is published only after every suite, the build and the gate
  have passed.

The model runs every step in every case, so that each result can be seen;
which steps the real nightly skips after a failure is not modelled.
"""

HIGH = 7.0   # a score at or above this is high or critical: red


def build(binaries):
    """Make one bill of materials per binary; stop at a component with no license."""
    sboms = {}
    for binary, components in binaries.items():
        for name, version, license_ in components:
            if not license_:
                return None, f"build stopped: {binary} links {name} {version}, which names no license"
        sboms[binary] = [f"{n} {v} ({l})" for n, v, l in components]
    return sboms, f"built: {len(sboms)} binaries, {len(sboms)} SBOMs, every component with a license"


def fixable_high(findings):
    """The rule of checks 1 and 3: red on a high or critical finding that has a fix."""
    if findings is None:
        return "FAIL", "the scanner did not run"
    red = [f for f in findings if f["score"] >= HIGH and f["fix"]]
    if red:
        return "FAIL", "; ".join(f"{f['in']}: score {f['score']}, a fix exists" for f in red)
    kept = [f for f in findings if f["score"] >= HIGH]
    note = f"{len(kept)} high with no fix: not red by this rule" if kept else "nothing high with a fix"
    return "pass", note


def own_tree(advisories, unsafe_crates):
    """Check 2: advisories graded by score, and the own crates compiled with unsafe code forbidden."""
    if advisories is None:
        return "FAIL", "the audit did not run"
    red = [a for a in advisories if a["score"] >= HIGH]
    if red:
        return "FAIL", "; ".join(f"advisory on {a['in']}: score {a['score']}" for a in red)
    if unsafe_crates is None:
        return "FAIL", "the compile with unsafe code forbidden did not run"
    if unsafe_crates:
        return "FAIL", "the compiler refused unsafe code in " + ", ".join(unsafe_crates)
    return "pass", "no high advisory; the own crates compile with unsafe code forbidden"


def image(package, findings):
    """Check 3: an image built from this run's package, started, checked, scanned."""
    if package is None:
        return "FAIL", "no package from this run to build an image from"
    return fixable_high(findings)


def release(name, suites, binaries, crates, advisories, unsafe_crates, image_findings):
    print(f"\n== {name}")
    failed = [s for s, ok in suites.items() if not ok]
    print(f"   suites: {len(suites) - len(failed)} passed, {len(failed)} failed"
          + (f" ({', '.join(failed)})" if failed else ""))
    sboms, said = build(binaries)
    print(f"   {said}")
    checks = [
        ("1 the crates of the tested source", fixable_high(crates)),
        ("2 the own tree", own_tree(advisories, unsafe_crates)),
        ("3 the image", image(sboms, image_findings)),
    ]
    for label, (result, why) in checks:          # each runs whatever the others found
        print(f"   gate {label}: {result} - {why}")
    gate = all(r == "pass" for _, (r, _) in checks)
    published = not failed and sboms is not None and gate
    print(f"   gate: {'passed' if gate else 'failed'}; "
          + ("PUBLISHED" if published else "not published"))


GOOD = {
    "server": [("crate-a", "1.4.0", "MIT"), ("crate-b", "0.9.2", "Apache-2.0")],
    "proxy": [("crate-a", "1.4.0", "MIT"), ("crate-c", "2.0.1", "MIT OR Apache-2.0")],
    "tool": [("crate-b", "0.9.2", "Apache-2.0")],
}
GREEN = {"suite-1": True, "suite-2": True, "suite-3": True}

release("every step passes", GREEN, GOOD, [], [], [], [])

release("a suite fails: the package is built and gated, and held",
        {**GREEN, "suite-2": False}, GOOD, [], [], [], [])

release("a component names no license",
        GREEN, {**GOOD, "tool": [("crate-d", "0.1.0", "")]}, [], [], [], [])

release("a high finding with a fix, in the crates",
        GREEN, GOOD, [{"in": "crate-c 2.0.1", "score": 8.1, "fix": True}], [], [], [])

release("a high finding with no fix yet",
        GREEN, GOOD, [{"in": "crate-b 0.9.2", "score": 7.5, "fix": False}], [], [], [])

release("the scanner cannot run",
        GREEN, GOOD, None, [], [], [])

release("unsafe code in an own crate",
        GREEN, GOOD, [], [], ["server-core"], [])

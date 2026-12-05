"""The two mappings of chapter 3.10, modelled with no database and no crate.

1. A role onto key ranges: may a role's grants, together, cover a range?
2. A provider's claims onto a LABAC subject by rules, with a version that
   moves only when the access moves.
3. A token that carries an account, a version and the levels asked, good
   only while its version is the stored subject's.

Every name in it - roles, keys, groups, people, the level names - is the
model's own. Nothing is signed: a token here is its claims, because the
point is what it carries, not how it is protected.
"""
import re

READ, WRITE, BOTH = 1, 2, 3
ZERO = b"\0"


# ---- 1. a role onto key ranges ---------------------------------------------

def interval(key, end):
    """etcd's convention: an empty end is the key alone, a zero byte every
    key from the key on, anything else the end, not included."""
    if end == b"":
        return key, key + b"\0", False          # [key, key+0x00): one key
    if end == ZERO:
        return key, None, True                  # unbounded
    return key, end, False


def permits(grants, key, end, want):
    if want not in (READ, WRITE, BOTH):
        return False
    lo, hi, unbounded = interval(key, end)
    spans = sorted(interval(k, e) for k, e, p in grants if p & want == want)
    covered = lo                                # covered up to here
    for s_lo, s_hi, s_unb in spans:
        if s_lo > covered:
            return False                        # a gap no later grant closes
        if s_unb:
            return True                         # every key from s_lo on
        if s_hi > covered:
            covered = s_hi
        if not unbounded and covered >= hi:
            return True
    return False


def show_ranges():
    print("1. a role onto key ranges: the grants together, not one of them")
    g = [(b"/app/", b"/app0", READ)]
    cases = [
        ("a prefix grant /app/ read", g, b"/app/x", b"", READ),
        ("  the same, a write", g, b"/app/x", b"", WRITE),
        ("  the whole prefix", g, b"/app/", b"/app0", READ),
        ("  past its end", g, b"/app/", b"/apq", READ),
    ]
    adj = [(b"c", b"e", READ), (b"a", b"c", READ)]
    gap = [(b"a", b"c", READ), (b"d", b"f", READ)]
    mixed = [(b"a", b"c", READ), (b"c", b"e", WRITE)]
    both = [(b"k", b"", BOTH)]
    unb = [(b"m", ZERO, READ)]
    cases += [
        ("adjacent a..c + c..e, listed c..e first", adj, b"b", b"d", READ),
        ("  the whole a..e", adj, b"a", b"e", READ),
        ("a gap: a..c + d..f, asked b..e", gap, b"b", b"e", READ),
        ("  asked d..e, inside one", gap, b"d", b"e", READ),
        ("read a..c + write c..e, read a..e", mixed, b"a", b"e", READ),
        ("a grant of 3 on k: read", both, b"k", b"", READ),
        ("  write", both, b"k", b"", WRITE),
        ("  a longer key kk", both, b"kk", b"", READ),
        ("every key from m on: z..", unb, b"z", ZERO, READ),
        ("  a..: starts before it", unb, b"a", ZERO, READ),
        ("a bounded a..m, asked a..", [(b"a", b"m", READ)], b"a", ZERO, READ),
        ("a want of 4", both, b"k", b"", 4),
    ]
    for label, grants, k, e, want in cases:
        print(f"   {label:<42} {'yes' if permits(grants, k, e, want) else 'no'}")


# ---- 2. claims onto a subject ----------------------------------------------

class Rule:
    def __init__(self, rid, claim, kind, pattern, group=None, label=None,
                 ceiling=None, pg_role=None, level=None):
        self.rid, self.claim, self.kind, self.pattern = rid, claim, kind, pattern
        self.group, self.label, self.ceiling = group, label, ceiling
        self.pg_role, self.level = pg_role, level

    def match(self, name, value):
        """None, or the captures: $0 the value, then the rest or the groups."""
        if name != self.claim:
            return None
        if self.kind in ("name", "id"):
            return [value] if value == self.pattern else None
        if self.kind == "prefix":
            return [value, value[len(self.pattern):]] if value.startswith(self.pattern) else None
        m = re.fullmatch(self.pattern, value)   # the whole value
        return [value, *m.groups()] if m else None


def fill(text, caps):
    return re.sub(r"\$(\d)", lambda m: caps[int(m.group(1))], text)


def map_subject(rules, claims):
    groups, labels, roles, levels, fired = set(), set(), [], {}, []
    ceiling = None
    for r in sorted(rules, key=lambda r: r.rid):        # id order
        for name, value in claims:
            caps = r.match(name, value)
            if caps is None:
                continue
            fired.append(r.rid)
            if r.group:
                groups.add(fill(r.group, caps))
            if r.label:
                k, v, cap = r.label
                labels.add((k, fill(v, caps), cap))
            if r.ceiling is not None:
                ceiling = r.ceiling if ceiling is None else min(ceiling, r.ceiling)
            if r.pg_role and fill(r.pg_role, caps) not in roles:
                roles.append(fill(r.pg_role, caps))
            if r.level:
                lname, lval = r.level
                v = fill(lval, caps)
                if v.isdigit():
                    levels[lname] = max(levels.get(lname, 0), int(v))
    if not fired:
        return None                                      # no rule, no subject
    return {"groups": groups, "labels": labels, "ceiling": ceiling,
            "roles": roles, "levels": levels, "fired": sorted(set(fired))}


def access(s):
    return None if s is None else (s["groups"], s["labels"], s["ceiling"],
                                   tuple(s["roles"]), s["levels"])


class Store:
    """one row per account: a version and the subject"""
    def __init__(self):
        self.rows = {}

    def remap(self, account, subject):
        old = self.rows.get(account)
        if subject is None:
            self.rows.pop(account, None)
            return None
        if old and access(old[1]) == access(subject):
            self.rows[account] = (old[0], subject)          # same access, same version
            return old[0]
        v = old[0] + 1 if old else 1
        self.rows[account] = (v, subject)
        return v


# ---- 3. the token ----------------------------------------------------------

def mint(store, account, asked=None):
    row = store.rows.get(account)
    if row is None:
        return "refused: no subject"
    own = row[1]["levels"]
    for name, lvl in (asked or {}).items():
        if lvl > own.get(name, 0):
            return f"refused: {name}={lvl} is above your own ({own.get(name, 0)})"
    t = {"sub": account, "ver": row[0]}
    if asked:
        t["lv"] = dict(asked)
    return t


def current(store, token):
    row = store.rows.get(token["sub"])
    return row is not None and row[0] == token["ver"]


def show_subjects():
    rules = [
        Rule(1, "groups", "regex", r"/teams/([a-z]+)", group="team-$1", pg_role="staff"),
        Rule(2, "groups", "prefix", "/site/", label=("site", "$1", 3)),
        Rule(3, "groups", "regex", r"/clear/L(\d+)", level=("clearance", "$1")),
        Rule(4, "groups", "regex", r"/clear/L(\w+)", level=("clearance", "$1")),
        Rule(5, "groups", "name", "/contractors", ceiling=2),
        Rule(6, "groups", "id", "g-7f3", group="auditors"),
        Rule(7, "groups", "name", "/teams/billing", ceiling=4),
    ]
    print("2. a provider's claims onto a subject, by rules in id order")
    store = Store()
    pat = [("groups", "/teams/billing"), ("groups", "/site/north"),
           ("groups", "/clear/L2"), ("groups", "/clear/L5"), ("groups", "/clear/Lx")]
    s = map_subject(rules, pat)
    v = store.remap("pat", s)
    print(f"   pat: groups {sorted(s['groups'])}, labels {sorted(s['labels'])}")
    print(f"        roles {s['roles']}, ceiling {s['ceiling']}, levels {s['levels']}")
    print(f"        rules fired {s['fired']}; version {v}")
    print(f"   the same claims again: version {store.remap('pat', map_subject(rules, pat))}")
    t1 = mint(store, "pat")
    print(f"   a token: {t1}; current: {current(store, t1)}")
    t2 = mint(store, "pat", {"clearance": 3})
    print(f"   asked clearance 3: {t2}")
    print(f"   asked clearance 6: {mint(store, 'pat', {'clearance': 6})}")
    print(f"   asked audit 1: {mint(store, 'pat', {'audit': 1})}")
    s = map_subject(rules, pat + [("groups", "/contractors")])
    v = store.remap("pat", s)
    print(f"   a contractor claim added: ceiling {s['ceiling']}, version {v}, "
          f"clearance still {s['levels']['clearance']}")
    print(f"   the token of version 1: current {current(store, t1)}; "
          f"the one at level 3: current {current(store, t2)}")
    print(f"   lee, claims of a group id g-7f3: {sorted(map_subject(rules, [('groups', 'g-7f3')])['groups'])}")
    kim = map_subject(rules, [("groups", "/teams")])
    store.remap("kim", kim)
    print(f"   kim, /teams alone: subject {kim}; token page {mint(store, 'kim')}")

    print("3. a group change at the provider, seen at the next sign-in")
    before = mint(store, "pat")
    print(f"   pat signs in: token {before}")
    moved = [c for c in pat if c[1] != "/teams/billing"] + [("groups", "/contractors"), ("groups", "/teams/support")]
    print("   the provider moves pat from /teams/billing to /teams/support")
    print(f"   until the next sign-in the token is current: {current(store, before)}")
    v = store.remap("pat", map_subject(rules, moved))
    after = mint(store, "pat")
    print(f"   next sign-in: version {v}, groups {sorted(store.rows['pat'][1]['groups'])}")
    print(f"   the new token {after}: current {current(store, after)}")
    print(f"   the token before: current {current(store, before)}")
    v = store.remap("pat", map_subject(rules, [("groups", "/site/north")]))
    print(f"   pat loses every group but a site: version {v}, still a subject (rule 2 fired)")
    v = store.remap("pat", map_subject(rules, []))
    print(f"   pat loses every group: subject {v}; token page {mint(store, 'pat')}")
    print(f"   the token before: current {current(store, after)}")


if __name__ == "__main__":
    show_ranges()
    show_subjects()

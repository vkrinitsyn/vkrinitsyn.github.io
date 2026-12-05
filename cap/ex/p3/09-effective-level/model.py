"""A model of LABAC as chapter 3.09 defines it: entries to one level, the
action scale and its ceiling, named levels, and the two halves of a row's
check. It imports nothing outside the standard library, opens nothing and
writes nothing. Every name in it is the model's own, not the crate's.
"""

ACTIONS = ["select", "insert", "update", "soft_delete", "delete", "ddl"]
APPROVALS = ["view", "comment", "recommend", "approve", "veto", "override"]
ANY = "*"


def action_level(action, kind_map, kind):
    """The level an action needs: the kind's own, else the scale's, else none."""
    if (kind, action) in kind_map:
        return kind_map[(kind, action)]
    for scale in (ACTIONS, APPROVALS):
        if action in scale:
            return scale.index(action) + 1
    return None


class Model:
    def __init__(self):
        self.resources = {}  # (kind, id) -> dict(parent, labels, private)
        self.entries = []    # dicts
        self.kind_map = {}   # (kind, action) -> level

    def resource(self, kind, rid, parent=None, labels=None, private=False):
        if rid == ANY or parent == ANY:
            raise ValueError("no resource is '*', nor has it as parent")
        self.resources[(kind, rid)] = dict(parent=parent, labels=labels or {},
                                           private=private)

    def entry(self, n, kind, rid, group, level, label=None, shared=False):
        self.entries.append(dict(n=n, kind=kind, rid=rid, group=group,
                                 level=level, label=label, shared=shared))

    # --- which entries match, and what a label caps them at
    @staticmethod
    def _label_cap(e, subject, judged_by):
        """None: no match. Otherwise the cap (0 caps nothing) and the label."""
        cond = e["label"]
        if cond is None:
            return 0, None
        if "=" in cond:
            key, value = cond.split("=", 1)
        else:
            key = cond
            if judged_by is None:  # no one resource to read a label from
                return None
            value = judged_by["labels"].get(key)
            if value is None:
                return None
        level = subject["labels"].get((key, value))
        if level is None:
            return None
        return level, f"{key}={value}"

    def _matches(self, e, subject):
        return e["group"] == ANY or e["group"] in subject["groups"]

    def level(self, subject, kind, rid):
        """The evaluator: candidates, match, highest after the label cap,
        0 denies, then the ceiling. Returns (level, why)."""
        res = self.resources.get((kind, rid))
        cands = [(e, ANY) for e in self.entries
                 if e["kind"] == kind and e["rid"] == ANY]
        if res is not None:
            cands += [(e, rid) for e in self.entries
                      if e["kind"] == kind and e["rid"] == rid]
            seen, cur = {rid}, res
            while not res["private"] and cur["parent"] is not None:
                pid = cur["parent"]
                if pid in seen:  # a loop of parents ends
                    break
                seen.add(pid)
                cands += [(e, pid) for e in self.entries
                          if e["kind"] == kind and e["rid"] == pid and e["shared"]]
                cur = self.resources.get((kind, pid))
                if cur is None:
                    break
        best, why = 0, "no entry matches"
        for e, on in cands:
            if not self._matches(e, subject):
                continue
            got = self._label_cap(e, subject, res)  # the child's label
            if got is None:
                continue
            cap, label = got
            lvl = min(e["level"], cap) if cap > 0 else e["level"]
            if lvl > best:
                best = lvl
                why = f"entry {e['n']} on {on}"
                if label:
                    why += f" through {label}"
                    if cap and cap < e["level"]:
                        why += f" (label caps {e['level']} to {cap})"
        if best == 0:
            return 0, why + ": 0 denies"
        c = subject.get("ceiling")
        if c is not None and best > c:
            return c, f"{why}, ceiling {c} cuts {best}"
        return best, why

    def allowed(self, subject, kind, rid, action):
        need = action_level(action, self.kind_map, kind)
        if need is None:
            return False, f"{action}: no level anywhere, refused"
        lvl, why = self.level(subject, kind, rid)
        ok = lvl > 0 and lvl >= need
        return ok, f"{action} needs {need}, has {lvl} ({why})"

    def any(self, subject, kind, action):
        """Every resource of a kind: only '*' entries with no label read
        from the resource count."""
        need = action_level(action, self.kind_map, kind)
        best = 0
        for e in self.entries:
            if e["kind"] != kind or e["rid"] != ANY or not self._matches(e, subject):
                continue
            got = self._label_cap(e, subject, None)
            if got is None:
                continue
            cap, _ = got
            best = max(best, min(e["level"], cap) if cap > 0 else e["level"])
        c = subject.get("ceiling")
        if c is not None:
            best = min(best, c)
        return need is not None and best > 0 and best >= need

    def ids(self, subject, kind, action):
        """The attribute half's list: built from the resources there are."""
        return sorted(r for (k, r) in self.resources
                      if k == kind and self.allowed(subject, k, r, action)[0])


def subject_of(matched, person_rows):
    """What matched rules make: the lowest ceiling among them, and each
    named level the highest a rule gives (a value that is no number of 0 or
    more gives nothing); a per-person row stands over the rules, name by
    name. The ceiling is not applied to a named level."""
    ceilings = [c for (_, _, c) in matched if c is not None]
    levels = {}
    for name, value, _ in matched:
        if name is not None and value.isdigit():
            levels[name] = max(levels.get(name, 0), int(value))
    levels.update(person_rows)
    return (min(ceilings) if ceilings else None), levels


def asked(own, ask):
    """A level asked is the top: never above the person's own; an unknown
    name's own is 0."""
    for name, lvl in ask.items():
        if lvl < 0 or lvl > own.get(name, 0):
            return f"refused: {name}={lvl} is above your own ({own.get(name, 0)})"
    return f"token top {ask}"


def row_check(m, subject, action, row, levels):
    """Both halves, ANDed: the row's unit in the list (or every unit),
    and the person's level >= 1 and the row's (empty = 0) at most it."""
    if m.any(subject, "unit", action):
        attr, how = True, "every unit"
    else:
        ids = m.ids(subject, "unit", action)
        attr, how = row["unit"] in ids, f"in {len(ids)} ids"
    own = levels.get("clearance", 0)
    rl = row["clearance"] if row["clearance"] is not None else 0
    lvl = own >= 1 and rl <= own
    return attr and lvl, f"{how}: {attr}; {own} >= 1 and {rl} <= {own}: {lvl}"


def main():
    m = Model()
    m.resource("unit", "org")
    m.resource("unit", "north", parent="org", labels={"unit": "north"})
    m.resource("unit", "south", parent="org", labels={"unit": "south"})
    m.resource("unit", "payroll", parent="org", labels={"unit": "payroll"},
               private=True)
    m.entry(1, "unit", "org", "staff", 1, shared=True)
    m.entry(2, "unit", "org", "admins", 6)
    m.entry(3, "unit", "north", ANY, 5, label="unit")
    m.entry(4, "unit", "payroll", "staff", 2, label="unit=payroll")
    m.entry(5, "unit", ANY, "auditors", 1)

    ana = dict(groups={"staff"}, labels={("unit", "north"): 3}, ceiling=None)
    ben = dict(groups={"admins"}, labels={}, ceiling=4)
    cy = dict(groups={"auditors"}, labels={}, ceiling=None)
    dee = dict(groups={"staff"}, labels={("unit", "payroll"): 0}, ceiling=None)

    print("1. the evaluator: one number per subject and resource, with its why")
    for who, s, rid in [("ana", ana, "north"), ("ana", ana, "south"),
                        ("ana", ana, "payroll"), ("dee", dee, "payroll"),
                        ("ben", ben, "org"), ("ben", ben, "north"),
                        ("cy", cy, "payroll"), ("ana", ana, "nowhere")]:
        lvl, why = m.level(s, "unit", rid)
        print(f"   {who:<4}{rid:<8} {lvl}  {why}")

    print("2. the action scale is cumulative; the kind may set its own")
    for a in ["select", "update", "soft_delete", "delete", "fly"]:
        ok, why = m.allowed(ana, "unit", "north", a)
        print(f"   ana north {a:<12}{'yes' if ok else 'no ':<4} {why.split(' (')[0]}")
    m.kind_map[("unit", "fly")] = 1
    ok, why = m.allowed(ana, "unit", "north", "fly")
    print(f"   ana north fly, the kind sets 1: {'yes' if ok else 'no'}")
    ok, _ = m.allowed(ben, "unit", "org", "ddl")
    print(f"   ben org ddl under ceiling 4: {'yes' if ok else 'no'}")

    print("3. named levels: another scale, no ceiling")
    matched = [("clearance", "5", None), ("clearance", "2", None), ("clearance", "-4", None),
               ("clearance", "seven", None), ("review", "3", None), (None, "", 1)]
    ceiling, levels = subject_of(matched, {})
    print(f"   rules give {levels}, ceiling {ceiling}")
    s = dict(groups={"admins"}, labels={}, ceiling=ceiling)
    print(f"   on org: action level {m.level(s, 'unit', 'org')[0]}, "
          f"named clearance {levels['clearance']}: the ceiling cut one, not the other")
    print(f"   a per-person row clearance 2: {subject_of(matched, {'clearance': 2})[1]}")
    print(f"   the row removed:        {subject_of(matched, {})[1]}")
    print(f"   no rule, no row: clearance {subject_of([], {})[1].get('clearance', 0)}")

    print("4. a level asked is never above your own")
    own = {"clearance": 4}
    for ask in [{"clearance": 2}, {"clearance": 5}, {"review": 1}, {"review": 0}]:
        print(f"   ask {ask}: {asked(own, ask)}")

    print("5. every unit of a kind: the '*' entry")
    print(f"   cy any unit select: {m.any(cy, 'unit', 'select')}, "
          f"update: {m.any(cy, 'unit', 'update')}")
    print(f"   ana any unit select (entry on one unit): {m.any(ana, 'unit', 'select')}")
    m.entry(6, "unit", ANY, "staff", 5, label="unit")
    print(f"   '*' entry reading the unit's own label: {m.any(ana, 'unit', 'select')}")
    capped = dict(cy, ceiling=0)
    print(f"   cy with ceiling 0: {m.any(capped, 'unit', 'select')}")
    try:
        m.resource("unit", ANY)
    except ValueError as e:
        print(f"   a resource named '*': refused ({e})")

    print("6. a row: which units (a list) AND how far up (one comparison)")
    print("   (who, row, its unit and level; then unit check; level check)")
    rows = [dict(id=1, unit="north", clearance=1), dict(id=2, unit="north", clearance=3),
            dict(id=3, unit="south", clearance=2), dict(id=4, unit="payroll", clearance=None)]
    people = [("ana", ana, {"clearance": 2}), ("cy", cy, {"clearance": 3}),
              ("dee", dee, {})]
    for who, s, lv in people:
        for r in rows:
            ok, why = row_check(m, s, "select", r, lv)
            print(f"   {who:<4}{r['id']} {r['unit']:<8}{'-' if r['clearance'] is None else r['clearance']:<3}"
                  f"{'reads' if ok else 'no   '} {why}")


if __name__ == "__main__":
    main()

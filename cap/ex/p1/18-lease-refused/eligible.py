#!/usr/bin/env python3
# 18-lease-refused/eligible.py - the lease rules, encoded, and run over the
# book's own schema.
#
# Simulated: a decision function and some arithmetic. No cluster, no
# database. Run it and the output below is what you get.
#
# The chapter gives the lease's conditions as prose and a table: which
# statements and key types get what, two bounds on every grant, two lease
# kinds at two consistency levels, and a heuristic that watches rather than
# being asked. Six paragraphs that together decide one yes or no.
#
# Prose that decides something can be encoded, and encoded prose can be run
# over a schema. The schema to hand is chapter 17's, which was built to cover
# every shape the level decision has - so it is a fair sample of what a real
# application looks like rather than a sample chosen to make a point.
#
#   Run: python3 eligible.py

# --- the rules, from chapter 18 ---------------------------------------------

# Statement and key type decide WHAT would be leased, if anything.
#   frame            a frame of integer keys, subterms estimated to cover
#                    about twenty seconds
#   capped_set       actual keys, up to a hundred of them
#   block            an estimated block of subterms for the same horizon
#   none             nothing, and the reason matters
def what_would_be_leased(statement, key_type):
    if statement == "delete":
        return None, "deletes are never leased"
    if statement == "update":
        if key_type == "int":
            return "frame", "a frame of keys over the horizon"
        if key_type in ("uuid", "text"):
            return "capped_set", "actual keys, capped at %d" % KEY_CAP
        return None, "update on a %s key is not leased" % key_type
    if statement == "insert":
        if key_type == "int":
            return "block", "an estimated block of subterms"
        return None, "insert on a %s key is not leased" % key_type
    raise ValueError(statement)


KEY_CAP = 100            # "up to a hundred" actual keys
HORIZON_S = 20.0         # "subterms estimated to cover about twenty seconds"
TERM_SHARE = 0.5         # "no more than half the subterms remaining"
RUN_LENGTH = 10          # ten check-ins in a row
WINDOW_S = 2.0           # inside a two-second window
MAX_TABLES = 4           # up to four tables in a transaction

# The consistency axis, as chapter 16 sets it out: three values, and the
# third one is what arms the key lease.
SC_LEVELS = ["off", "on", "leases"]


def lease_kinds_available(sc):
    """Two kinds of lease at two levels. A shard's lease is available from
    sequential consistency upwards; the heuristic's key lease needs the
    third level."""
    out = []
    if sc in ("on", "leases"):
        out.append("shard")
    if sc == "leases":
        out.append("key")
    return out


def decide(statement, key_type, sc, sources, writes_per_window,
           is_leader=False, has_pk=True, tables_in_tx=1):
    """Returns (granted_kind_or_None, [reasons]). Every refusal names the
    rule that refused it - a lease refused for two reasons is a different
    thing from a lease refused for one."""
    reasons = []

    if is_leader:
        reasons.append("this node IS the leader - a lease amortises a hop "
                       "it does not make")
    if not has_pk:
        reasons.append("no primary key column")
    if tables_in_tx > MAX_TABLES:
        reasons.append("%d tables in the transaction, over the %d the "
                       "heuristic allows" % (tables_in_tx, MAX_TABLES))

    kinds = lease_kinds_available(sc)
    if "key" not in kinds:
        if "shard" in kinds:
            reasons.append("sequential consistency is `%s`, and the key "
                           "lease needs the third level" % sc)
        else:
            reasons.append("below sequential consistency, so neither kind "
                           "of lease is available")

    kind, note = what_would_be_leased(statement, key_type)
    if kind is None:
        reasons.append(note)

    if sources > 1:
        reasons.append("%d nodes write this table, and the heuristic needs "
                       "no other node modifying it in the window" % sources)

    if writes_per_window < RUN_LENGTH:
        rate = ("fewer than 0.01" if writes_per_window < 0.01
                else "about %.3g" % writes_per_window)
        reasons.append("%s writes per %.0f s window, and the heuristic "
                       "needs %d in a row"
                       % (rate, WINDOW_S, RUN_LENGTH))

    if reasons:
        return None, reasons
    return kind, [note]


# --- chapter 17's schema, with what chapter 17 decided about it -------------
# `sc` is the sequential-consistency field of the level that chapter's table
# assigns. `sources` is its question 3 answer. `per_window` is writes to
# this table per two-second window, from how the chapter describes the
# workload - see WORKLOAD below for where each number comes from.

STMT = {"accounts": "update", "postings": "insert", "sessions": "update",
        "products": "update", "events": "insert", "patients": "update",
        "rates": "update"}

SCHEMA = [
    # name        key     sc        sources  per_window  commit level
    ("accounts",  "int",  "on",     3,       400.0,  "nodes count 1"),
    ("postings",  "int",  "on",     3,       400.0,  "nodes count 1"),
    ("sessions",  "int",  "off",    1,       370.0,  "nodes count 0"),
    ("products",  "text", "off",    1,       0.02,   "nodes count 1"),
    ("events",    "uuid", None,     3,       400.0,  "none"),
    ("patients",  "int",  "?",      1,       20.0,   "nodes count 1, by zone"),
    ("rates",     "text", "on",     1,       8e-7,   "half"),
]

WORKLOAD = """
  accounts, postings  "written by the application, from any node", in the
                      ledger transaction; taken at the measured rate below
  sessions            "rewritten on nearly every request" - the same rate,
                      one write per request
  products            "one back-office path writes it" - taken as one price
                      change a minute
  events              "every node, at high volume" - the ledger rate again
  patients            the nodes in one jurisdiction, taken at a twentieth of
                      the ledger rate
  rates               "an operator, monthly" - one write per 30 days
"""

# The measured rate, from chapter 18's own best row and prices.py's estimate
# of the statement count behind it.
TPS = 62.0
STMTS_PER_TX = 3.03
STMTS_PER_S = TPS * STMTS_PER_TX

def wrapped(text, first="     ", rest="       ", width=74):
    """The book wraps prose at about 75 columns and so does its output."""
    line = first
    for w in text.split():
        if len(line) + len(w) + 1 > width:
            print(line)
            line = rest + w
        else:
            line += (" " if line.strip() else "") + w
    print(line)


bar = "=" * 76
print()
print(bar)
print("1. the rules, run over chapter 17's seven tables")
print(bar)
print(WORKLOAD)
print("  Writes per second at the chapter's own best measured rate:")
print("  %.1f tps x %.2f write statements = %.1f statements per second,"
      % (TPS, STMTS_PER_TX, STMTS_PER_S))
print("  so about %.0f per two-second window." % (STMTS_PER_S * WINDOW_S))
print()
print("  %-10s %6s %7s %8s %12s" % ("table", "key", "sc", "sources",
                                      "lease"))
print("  " + "-" * 48)
granted = []
refused = []
undecided = []
verdicts = []
for name, key, sc, sources, per_window, _lvl in SCHEMA:
    if sc in (None, "?"):
        # `none` has no check-in to amortise at all, and `?` is a field
        # chapter 17's table does not give. Neither is a refusal by rule.
        kind, reasons = None, []
        if sc is None:
            reasons = ["commit level `none`: no cluster number is taken, so "
                       "there is no check-in to amortise"]
            k2, n2 = what_would_be_leased(STMT[name], key)
            if k2 is None:
                reasons.append("and " + n2)
            refused.append((name, reasons))
            verdict = "no"
        else:
            reasons = ["chapter 17 does not give this table's sequential "
                       "consistency field, so the rule cannot be applied"]
            undecided.append((name, reasons))
            verdict = "UNDECIDED"
    else:
        kind, reasons = decide(STMT[name], key, sc, sources, per_window)
        verdict = kind if kind else "no"
        if kind:
            granted.append((name, reasons))
        else:
            refused.append((name, reasons))
    print("  %-10s %6s %7s %8s %12s"
          % (name, key, sc if sc else "-", sources, verdict))
    verdicts.append((name, reasons))
print()
print("  and the rule that decided each one:")
print()
for name, reasons in verdicts:
    print("  %s" % name)
    for r in reasons:
        wrapped(r)
print()
print("  granted %d, refused %d, undecided %d, of %d"
      % (len(granted), len(refused), len(undecided), len(SCHEMA)))
print()
print("  Zero. Not one table in the book's own worked schema can hold the")
print("  heuristic's key lease, and no two of them are refused for the same")
print("  reason:")
print()
print("    accounts, postings   the level is `on` and the key lease needs the")
print("                         third one - AND more than one node writes")
print("                         them, which the heuristic forbids by itself")
print("    sessions             below sequential consistency entirely, so")
print("                         neither kind of lease exists there")
print("    products             the same, and a back-office path writing")
print("                         one price a minute never produces ten")
print("                         check-ins in two seconds either")
print("    events               `none`: there is no check-in to amortise,")
print("                         and an insert on a uuid key is not leased")
print("    rates                the level is `on`, and an operator writing")
print("                         monthly never produces ten check-ins in two")
print("                         seconds")
print("    patients             undecidable from the book")
print()
print("  That is not a criticism of the feature. It is a statement of what")
print("  the feature is FOR, and the chapter says so in its own words - the")
print("  heuristic is narrow on purpose. What the enumeration adds is how")
print("  narrow: the target is a hot keyed table, at the top consistency")
print("  level, written repeatedly from one node that is not the leader. A")
print("  schema assembled to cover every shape of the LEVEL decision")
print("  happens to contain no instance of it.")

print()
print(bar)
print("2. the whole decision space")
print(bar)
print()
print("Three statements, four key types, three consistency levels. Every")
print("combination, with the heuristic's other conditions satisfied, so this")
print("is the ceiling on what the rules can grant.")
print()
space = {}
for statement in ("insert", "update", "delete"):
    for key in ("int", "uuid", "text", "other"):
        for sc in SC_LEVELS:
            kind, _ = decide(statement, key, sc, 1, 400.0)
            space[(statement, key, sc)] = kind
total = len(space)
counts = {}
for v in space.values():
    counts[v] = counts.get(v, 0) + 1
for k in sorted(counts, key=lambda x: (x is None, str(x))):
    print("  %-12s %4d of %d  (%4.1f%%)"
          % (k if k else "refused", counts[k], total,
             counts[k] / total * 100.0))
print()
print("  %-16s %-8s %-8s %-11s" % ("statement, key", "sc off", "sc on",
                                     "sc leases"))
print("  " + "-" * 46)
for statement in ("insert", "update", "delete"):
    for key in ("int", "uuid", "text", "other"):
        row = [space[(statement, key, sc)] or "-" for sc in SC_LEVELS]
        print("  %-16s %-8s %-8s %-11s"
              % (statement + " " + key, row[0], row[1], row[2]))
print()
print("  Two things the table makes obvious that the prose does not:")
print()
level_alone = sum(1 for (s, k, sc), v in space.items()
                  if v is None and sc != "leases"
                  and space[(s, k, "leases")] is not None)
print("  * The consistency level is a GATE and not a parameter. Of the %d"
      % total)
print("    combinations, %d are refused. %d of those are refused BY THE"
      % (counts.get(None, 0), level_alone))
print("    LEVEL ALONE: the same statement on the same key type is leased")
print("    one level up. The other %d are refused by the statement or the"
      % (counts.get(None, 0) - level_alone))
print("    key type, and no level rescues them.")
print("  * A DELETE is refused at every level and on every key type. It is")
print("    the only row of the statement table with no exceptions, which is")
print("    worth knowing before designing around it.")

print()
print(bar)
print("3. the one-field change, and what chapter 16 says it costs")
print(bar)
print()
print("`accounts` and `postings` are the schema's near misses: integer keys,")
print("written constantly, at sequential consistency `on` - one field short")
print("of the level the key lease needs. So arm it. The chapter says arming")
print("is a property of the table now rather than a global switch, which is")
print("exactly one configuration field on one table.")
print()
for name in ("accounts", "postings"):
    row = [r for r in SCHEMA if r[0] == name][0]
    kind, reasons = decide(STMT[name], row[1], "leases", row[3], row[4])
    print("  %-10s at sc=leases -> %s"
          % (name, kind if kind else "still refused"))
    for r in reasons:
        wrapped(r, first="                 ", rest="                 ")
print()
print("  Still refused, and now for the reason that was always the real one:")
print("  chapter 17 answers question 3 for these tables as `more than one`")
print("  source. The heuristic needs no other node modifying the table in")
print("  the window. A table written from every node cannot hold a key")
print("  lease at any level, and no configuration changes that - it is a")
print("  property of the application's routing, which is chapter 17's")
print("  question 3 and `ex/p1/17-second-writer`'s whole subject.")
print()
print("  And the field change is not free even where it works. Chapter 16's")
print("  rule: a transaction runs at the strongest level among the tables it")
print("  writes. Raising `accounts` to the third level raises every")
print("  transaction that writes `accounts` - which in chapter 17's own")
print("  transaction table is three of six:")
print()
print("    post a payment                      accounts, postings")
print("    post a payment, and log it          accounts, postings, events")
print("    sign in, and touch accounts         sessions, accounts")
print()
print("  So the lease is bought by making three transactions stronger, and")
print("  what the third level costs against the second is **not published**")
print("  anywhere in this book. Arming a lease to make writes cheaper, at")
print("  the price of a level whose cost is unmeasured, is a trade an")
print("  operator cannot currently evaluate. That is the finding, and it is")
print("  a gap in the measurements rather than in the design.")

print()
print(bar)
print("4. which bound actually binds")
print(bar)
print()
print("Every grant carries two bounds: about twenty seconds of subterms, and")
print("no more than half the subterms left in the term. For a uuid or text")
print("key there is a third, and it is the one that matters: a hundred")
print("actual keys.")
print()
print("  statements per second at the measured rate   %7.1f" % STMTS_PER_S)
print("  the %.0f s horizon is therefore about         %7.0f subterms"
      % (HORIZON_S, STMTS_PER_S * HORIZON_S))
print("  which the half-a-term bound overrides below  %7.0f remaining"
      % (STMTS_PER_S * HORIZON_S / TERM_SHARE))
print()
cap_seconds = KEY_CAP / STMTS_PER_S
print("  a capped set of %d DISTINCT keys covers       %7.3f s"
      % (KEY_CAP, cap_seconds))
print("  so against the horizon it is short by a factor of %.0f"
      % (HORIZON_S / cap_seconds))
print()
print("  Which is the whole difference between the two key cases, and it is")
print("  a difference in kind:")
print()
print("  * An INTEGER key gets a FRAME - a range - so the horizon is the")
print("    binding bound and a lease lasts the twenty seconds it says.")
print("  * A UUID OR TEXT key gets ACTUAL KEYS, so the lease lasts until the")
print("    workload has touched a hundred and one distinct keys. If the")
print("    workload spreads over keys, that is half a second at this rate")
print("    and the lease is re-granted %.0f times inside one horizon, which"
      % (HORIZON_S / cap_seconds))
print("    is not amortisation.")
print()
print("  And the case where it works is the realistic one, which is why the")
print("  heuristic WATCHES rather than being asked: a hot table is usually")
print("  hot on a few keys. A hundred keys rewritten repeatedly is a lease")
print("  that lasts; a hundred keys written once each is a lease that")
print("  expires before the grant is worth the request. Nothing in the")
print("  configuration distinguishes those two workloads - only the")
print("  heuristic's own observation does, and it observes TABLES rather")
print("  than key spread.")
print()
print("  That is a question this book cannot answer and a real cluster could")
print("  in an afternoon: for a text-keyed table, what is the distinct-key")
print("  rate? Below about %.0f distinct keys per second the cap is slack."
      % (KEY_CAP / HORIZON_S))

print()
print(bar)
print("5. what this cannot show")
print(bar)
print()
print("* It encodes the rules AS THE CHAPTER STATES THEM. Where the chapter")
print("  is approximate - 'about twenty seconds', 'up to a hundred' - the")
print("  code is approximate in the same place, and where the chapter is")
print("  silent the code refuses rather than guessing.")
print("* No grant is observed. The book documents no read surface for the")
print("  leader's lease registry, so nothing here or in refusals.sql can")
print("  show that a lease was or was not granted. That is the single")
print("  biggest limitation of this directory and refusals.sql says so in")
print("  its own words.")
print("* The write rates in part 1 are taken from how the chapter describes")
print("  each table's workload, scaled by one measured throughput figure.")
print("  They are the right order of magnitude and they are not")
print("  measurements. Only `rates` and `products` depend on them at all -")
print("  the other five are refused by rules that do not involve a rate.")
print("* The thresholds are defaults. The chapter says each is")
print("  configurable, and it also says there is no sensitivity study, so a")
print("  cluster tuned differently decides differently and this file would")
print("  have to be re-run with its numbers.")
print("* `patients` stays undecided rather than being guessed at. One")
print("  missing field in one table of the book, found the same way")
print("  `ex/p1/17-six-tables` found the `rates` row: by encoding the")
print("  procedure instead of reading the answer.")
print()

# --- assertions ------------------------------------------------------------
assert len(granted) == 0, granted
assert len(undecided) == 1 and undecided[0][0] == "patients"
assert len(refused) == len(SCHEMA) - 1

# a delete is refused everywhere, on every key, at every level
for key in ("int", "uuid", "text", "other"):
    for sc in SC_LEVELS:
        assert space[("delete", key, sc)] is None

# the key lease exists only at the third level
assert all(v is None for (s, k, sc), v in space.items() if sc != "leases")
assert space[("update", "int", "leases")] == "frame"
assert space[("update", "text", "leases")] == "capped_set"
assert space[("insert", "int", "leases")] == "block"

# arming the level does not rescue a table more than one node writes
assert decide("update", "int", "leases", 3, 400.0)[0] is None

# the capped set is the binding bound by a wide margin at this rate
assert HORIZON_S / cap_seconds > 30.0
assert level_alone == 8 and counts.get(None, 0) == 32
print("all assertions hold.")
print()

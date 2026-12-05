#!/usr/bin/env python3
"""16-every-refusal/classify.py - the handler each refusal wants.

Class: Simulated. No database, no cluster, no network: a scripted sequence
of failures and two classifiers, one naive and one following the chapter's
table. It ran on the authoring machine and its output is in README.md.

The chapter gives four SQL states and what to do about each. The table is
the useful part of the chapter for an application author, and a table is
easy to nod at and hard to implement correctly - so this is the table as
code, with a workload that catches the two mistakes a reader is most likely
to make:

    retrying 0A000, which can never succeed, and
    retrying 55409 silently, which throws away the user's premise.

Chapter 03's claim 12 is the frame: a refusal with a message is a correct
outcome, and the application's job is to route it. Routing is the word that
matters. Two of these four are retried - one of them a minute later - one is
answered, one is a bug in the transaction's shape.
"""

# ---------------------------------------------------------------------------
# The chapter's table, as data.
# ---------------------------------------------------------------------------

RETRY = "retry"                 # same transaction, new attempt, now
REDECIDE = "re-read and decide" # the premise changed - the caller must look
WAIT = "wait, then retry"       # not inside a request's latency budget
RESTRUCTURE = "restructure"     # no retry will ever succeed
ANSWER = "answer"               # this IS the result; tell the user

CLUSTER_CODES = {
    "55409": dict(
        what="a conflict a retry would run over: the row changed underneath "
             "this write - a stale premise, not a stale read - or two "
             "writers met under sequential consistency, or a merge's two "
             "patches touch the same path",
        action=REDECIDE, attempts=1, backoff_ms=0,
        note="chapter 03 routes a changed premise to the user rather than "
             "retrying silently"),
    "40001": dict(
        what="a conflict a retry resolves: the retry merges onto the other "
             "write, the younger of two in-flight writes gives way, a lower "
             "subterm arrived after a higher one committed, or a 55409 "
             "under the delta setting",
        action=RETRY, attempts=3, backoff_ms=5,
        note="the same code path the application already has for "
             "single-node PostgreSQL"),
    "55000": dict(
        what="the row is under repair: a divergence was detected and the "
             "leader blocked it cluster-wide",
        action=WAIT, attempts=2, backoff_ms=60000,
        note="re-checked every minute and released when the copies agree - "
             "so this does not belong inside a request"),
    "0A000": dict(
        what="a savepoint or EXCEPTION block tried to roll back part of a "
             "replicated write",
        action=RESTRUCTURE, attempts=0, backoff_ms=0,
        note="chapter 11's boundary refuses to half-replicate; no retry "
             "will ever succeed"),
}

# The codes that are NOT cluster codes and must not be swept into the same
# handler. These are the database answering the question that was asked.
APPLICATION_CODES = {
    "23505": "unique violation - the duplicate IS the answer",
    "23P01": "exclusion violation - the overlap IS the answer",
    "23514": "check violation - the invariant IS the answer",
}


def classify(code):
    """The chapter's table, applied. Returns (action, attempts, backoff)."""
    if code in CLUSTER_CODES:
        c = CLUSTER_CODES[code]
        return c["action"], c["attempts"], c["backoff_ms"]
    if code in APPLICATION_CODES:
        return ANSWER, 0, 0
    # Anything else: do not invent a policy for a code you have not read.
    return RESTRUCTURE, 0, 0


def classify_naive(code):
    """What a reader writes when they skim the table.

    "Retry on 40xxx and 55xxx, those are the cluster ones." It gets two of
    the four right and the two it gets wrong are the two that cost something.
    """
    if code.startswith("40") or code.startswith("55") or code.startswith("0A"):
        return RETRY, 3, 5
    return ANSWER, 0, 0


# ---------------------------------------------------------------------------
# A workload. Each operation is a list of outcomes raised on successive
# attempts, ending in None for a success - except the one that models 55000,
# which is not a script at all.
#
# The chapter says a row under repair is "re-checked every minute and
# released when the copies agree". So the operation that meets 55000
# succeeds when enough TIME has passed and not when enough attempts have
# been made, and modelling it as a fixed script would hide the only thing
# about it that matters: whether the handler's backoff is on the right scale.
# ---------------------------------------------------------------------------

RELEASE_MS = 60000      # the repair's re-check interval, from the chapter

WORKLOAD = [
    ("transfer-1",   ["40001", None]),
    ("transfer-2",   [None]),
    ("transfer-3",   ["40001", "40001", None]),
    ("price-update", ["55409", None]),        # premise changed - do NOT retry
    ("audit-append", ["0A000"]),              # savepoint inside a replicated
                                              # write: never succeeds
    ("ledger-post",  "under-repair"),         # 55000 until the repair lands
    ("signup",       ["23505"]),              # the duplicate is the answer
    ("booking",      ["23P01"]),              # the overlap is the answer
    ("transfer-4",   ["40001", "40001", "40001", "40001"]),  # never succeeds
    ("cover-check",  ["23514"]),              # the invariant is the answer
]


class Stats:
    def __init__(self, name):
        self.name = name
        self.attempts = 0
        self.completed = []
        self.answered = 0
        self.routed_to_caller = 0
        self.given_up = 0
        self.spent_on_0a000 = 0
        self.slept_ms = 0
        self.wrong_outcome = []


def outcome_of(spec, attempt, waited_ms):
    """What the database says on this attempt."""
    if spec == "under-repair":
        return None if waited_ms >= RELEASE_MS else "55000"
    return spec[attempt] if attempt < len(spec) else spec[-1]


def run(classifier, label):
    st = Stats(label)
    for name, spec in WORKLOAD:
        attempt = 0
        waited = 0
        while True:
            outcome = outcome_of(spec, attempt, waited)
            st.attempts += 1
            if outcome is None:
                st.completed.append(name)
                break

            action, budget, backoff = classifier(outcome)

            if action == ANSWER:
                st.answered += 1
                break
            if action == REDECIDE:
                st.routed_to_caller += 1
                break
            if action == RESTRUCTURE:
                st.given_up += 1
                break

            # RETRY or WAIT
            if outcome == "0A000":
                st.spent_on_0a000 += 1
            if outcome == "55409" and action == RETRY:
                st.wrong_outcome.append(
                    "%s: premise changed, retried silently" % name)
            attempt += 1
            if attempt >= budget:
                st.given_up += 1
                break
            waited += backoff
            st.slept_ms += backoff
    return st


def report(st):
    print("  %s" % st.name)
    print("    attempts made                      %6d" % st.attempts)
    print("    operations completed               %6d" % len(st.completed))
    print("    answered by a constraint           %6d" % st.answered)
    print("    routed back to the caller          %6d" % st.routed_to_caller)
    print("    given up on                        %6d" % st.given_up)
    print("    attempts spent on 0A000            %6d" % st.spent_on_0a000)
    print("    total backoff, ms                  %6d" % st.slept_ms)
    print("    completed: %s" % ", ".join(st.completed))
    if st.wrong_outcome:
        print("    WRONG OUTCOMES:")
        for w in st.wrong_outcome:
            print("      - %s" % w)
    print()


def line(ch="-", n=74):
    print(ch * n)


def main():
    print()
    line("=")
    print("PART 1 - the chapter's table, as code")
    line("=")
    print()
    print("  %-7s %-20s %-9s %s" % ("state", "action", "attempts", "backoff"))
    for code in ("55409", "40001", "55000", "0A000"):
        c = CLUSTER_CODES[code]
        print("  %-7s %-20s %-9s %s ms"
              % (code, c["action"], c["attempts"], c["backoff_ms"]))
    print()
    print("  and the three that are NOT cluster refusals:")
    for code, what in sorted(APPLICATION_CODES.items()):
        print("  %-7s %-20s %s" % (code, ANSWER, what))
    print()
    print("  Four states, four actions. Only two of the four are retried,")
    print("  and the two that are not are the two a reader gets wrong.")
    print()

    line("=")
    print("PART 2 - the same workload through both classifiers")
    line("=")
    print()
    good = run(classify, "the chapter's table")
    naive = run(classify_naive, "retry on 40xxx, 55xxx and 0A000")
    report(good)
    report(naive)

    line("=")
    print("PART 3 - the difference, and what each half of it costs")
    line("=")
    print()
    print("  attempts, naive minus correct        %6d"
          % (naive.attempts - good.attempts))
    print("  of which spent on 0A000              %6d"
          % (naive.spent_on_0a000 - good.spent_on_0a000))
    print("  total backoff, naive, ms             %6d" % naive.slept_ms)
    print("  total backoff, correct, ms           %6d" % good.slept_ms)
    print("  silently wrong outcomes, naive       %6d" % len(naive.wrong_outcome))
    print("  silently wrong outcomes, correct     %6d" % len(good.wrong_outcome))
    print()
    print("  Both finished %d operations, and they are not the same %d."
          % (len(good.completed), len(good.completed)))
    print("    only the correct one finished: %s"
          % ", ".join(sorted(set(good.completed) - set(naive.completed))))
    print("    only the naive one finished:   %s"
          % ", ".join(sorted(set(naive.completed) - set(good.completed))))
    print()
    print("  That is the finding, and it is worth more than the attempt")
    print("  count: a handler that gets the table wrong does not obviously")
    print("  do less work. It does the same amount and one piece of it is")
    print("  the wrong piece. `price-update` met a changed premise and the")
    print("  naive handler wrote it anyway; `ledger-post` met a row under")
    print("  repair and the naive handler's 5 ms backoff never outlasted a")
    print("  repair that is re-checked once a minute, so it gave up on the")
    print("  one operation that was going to succeed.")
    print()
    print("  The attempt count is the cheap half of the difference. The")
    print("  expensive half has no number in it: a 55409 retried silently")
    print("  re-reads nothing and decides nothing, so it either writes the")
    print("  same stale premise again or succeeds on a row the user never")
    print("  looked at. Chapter 03 calls that a changed premise and routes")
    print("  it to the user, and chapter 09's refusals are the same")
    print("  argument from the other side.")
    print()
    print("  0A000 is the one that cannot be fixed by waiting. It says the")
    print("  TRANSACTION'S SHAPE is wrong - a savepoint or an EXCEPTION")
    print("  block around part of a replicated write - so the retry loop is")
    print("  the wrong place to put the fix, and every attempt it makes is")
    print("  spent on an outcome that was decided before the first one.")
    print()
    print("  55000 is the one that must not be retried INSIDE a request.")
    print("  The row is under repair and is re-checked every minute, so a")
    print("  handler that retries it on a 5 ms backoff burns its whole")
    print("  budget to no purpose. Chapter 04's service level is where that")
    print("  belongs, and the honest handling is to fail the request and")
    print("  tell somebody.")
    print()

    # What has to hold, or this file is wrong about something.
    assert classify("0A000")[0] == RESTRUCTURE
    assert classify("0A000")[1] == 0, "0A000 must never be retried"
    assert classify("55409")[0] == REDECIDE
    assert classify("55000")[2] >= 1000, (
        "55000's backoff must be far outside a request's budget")
    assert classify("23505")[0] == ANSWER
    assert len(good.wrong_outcome) == 0
    assert len(naive.wrong_outcome) >= 1, (
        "the naive classifier is supposed to get 55409 wrong")
    assert naive.attempts > good.attempts
    assert "ledger-post" in good.completed, (
        "the correct handler's backoff must be able to outlast a repair")
    assert "ledger-post" not in naive.completed, (
        "a 5 ms backoff cannot outlast a repair re-checked once a minute")
    assert "price-update" not in good.completed, (
        "a changed premise is routed to the caller, not completed")
    assert len(good.completed) == len(naive.completed), (
        "the interesting case is equal counts over different sets - if this "
        "ever stops holding, the workload changed and the prose above needs "
        "rewriting rather than the assertion relaxing")
    print("all assertions passed")
    print()


if __name__ == "__main__":
    main()

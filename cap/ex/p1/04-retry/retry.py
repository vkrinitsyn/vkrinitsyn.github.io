#!/usr/bin/env python3
"""04-retry/retry.py - a bounded retry, and the assertion that makes it safe.

Simulated: a self-contained model, no database. It runs as printed -

    python -I retry.py

- and the output in README.md is the real output of this program. It models the
  client-side rule chapter 04 argues for; it is evidence about the argument,
  never about the product's code.

The model has three parts:

  * a server that commits a write and then, sometimes, fails on the way back -
    the ambiguous failure, where the client cannot tell whether its write
    happened;
  * a key that is unique, so a second attempt at the same logical write is
    REFUSED rather than merged. This is the property that makes an automatic
    retry safe, and the whole example is here to assert it;
  * a client with a bounded retry schedule: attempt, 50 ms, 200 ms, then
    surface to the user.

What it asserts, over every request: no logical write was applied twice. What it
reports: how much extra wait the retries cost, and what share of a 99.99%
monthly budget that is.
"""

import random

SCHEDULE_MS = (0.0, 50.0, 200.0)      # attempt, then two bounded retries
WRITE_MS = 18.257                     # chapter 02's most expensive measured case
REQUESTS = 20000
SEED = 20260929

# Three ways the attempt can go wrong, and one of them is the interesting one.
P_FAIL_BEFORE_COMMIT = 0.004          # nothing applied; a retry must happen
P_FAIL_AFTER_COMMIT = 0.004           # APPLIED, but the client never heard
P_TIMEOUT = 0.002                     # the client does not know which it was


class Server(object):
    """One table, one unique key. The only state that matters is which logical
    writes have been applied."""

    def __init__(self, rng):
        self.rng = rng
        self.applied = {}             # request id -> times applied
        self.refusals = 0

    def write(self, req_id):
        """Returns one of: 'ok', 'duplicate', 'lost-ack', 'failed', 'timeout'.
        'lost-ack' and 'timeout' are indistinguishable to the caller - that is
        the point of the ambiguous failure."""
        roll = self.rng.random()
        if roll < P_FAIL_BEFORE_COMMIT:
            return "failed"           # nothing was written
        # The write reaches the engine. The unique key decides what happens.
        if req_id in self.applied:
            self.refusals += 1
            return "duplicate"        # refused, not merged - the safety property
        roll2 = self.rng.random()
        if roll2 < P_FAIL_AFTER_COMMIT:
            self.applied[req_id] = self.applied.get(req_id, 0) + 1
            return "lost-ack"         # committed, and the answer never arrived
        if roll2 < P_FAIL_AFTER_COMMIT + P_TIMEOUT:
            self.applied[req_id] = self.applied.get(req_id, 0) + 1
            return "timeout"          # same, from the client's side
        self.applied[req_id] = self.applied.get(req_id, 0) + 1
        return "ok"


def client(server, req_id):
    """The bounded retry. Returns (outcome, attempts, waited_ms)."""
    waited = 0.0
    for attempt, backoff in enumerate(SCHEDULE_MS, start=1):
        waited += backoff
        r = server.write(req_id)
        waited += WRITE_MS
        if r == "ok":
            return ("applied", attempt, waited)
        if r == "duplicate":
            # The retry found its own earlier write. The correct report to the
            # user is success, because the write did happen - once.
            return ("applied-on-retry", attempt, waited)
        # 'failed', 'lost-ack' and 'timeout' all look the same here: unknown.
    return ("surfaced", len(SCHEDULE_MS), waited)


def main():
    rng = random.Random(SEED)
    server = Server(rng)

    outcomes = {}
    attempts_hist = {}
    total_wait = 0.0
    extra_wait = 0.0

    for i in range(REQUESTS):
        req_id = "req-%06d" % i
        outcome, attempts, waited = client(server, req_id)
        outcomes[outcome] = outcomes.get(outcome, 0) + 1
        attempts_hist[attempts] = attempts_hist.get(attempts, 0) + 1
        total_wait += waited
        extra_wait += waited - WRITE_MS

    print("A BOUNDED RETRY: attempt, +%.0f ms, +%.0f ms, then surface"
          % (SCHEDULE_MS[1], SCHEDULE_MS[2]))
    print("  %d requests, write latency %.3f ms, seed %d\n"
          % (REQUESTS, WRITE_MS, SEED))

    print("outcomes")
    for k in sorted(outcomes):
        print("  %-18s %6d  %5.2f%%"
              % (k, outcomes[k], 100.0 * outcomes[k] / REQUESTS))
    print("\nattempts used")
    for k in sorted(attempts_hist):
        print("  %d attempt%s      %6d  %5.2f%%"
              % (k, " " if k == 1 else "s", attempts_hist[k],
                 100.0 * attempts_hist[k] / REQUESTS))

    # The assertion. Not a summary line: a failure here stops the program.
    twice = {k: v for k, v in server.applied.items() if v > 1}
    print("\nTHE ASSERTION: no logical write applied twice")
    print("  distinct writes applied: %d" % len(server.applied))
    print("  applied more than once:  %d" % len(twice))
    print("  retries refused as duplicates: %d" % server.refusals)
    assert not twice, "a retried write applied twice: %r" % sorted(twice)[:5]
    print("  -> held. A retry is safe BECAUSE the duplicate was refused,")
    print("     not because the client was careful.")

    # What the extra waiting costs, against the budget it is spent from.
    budget_min = 43200 * (100 - 99.99) / 100.0
    extra_min = extra_wait / 1000.0 / 60.0
    print("\nWHAT THE RETRIES COST")
    print("  extra wait, all requests: %.1f ms (%.4f minutes)"
          % (extra_wait, extra_min))
    print("  a 99.99%% month allows:    %.2f minutes" % budget_min)
    print("  this run spent:           %.4f%% of that budget"
          % (100.0 * extra_min / budget_min))
    print("  per-request mean wait:    %.3f ms (one attempt would be %.3f)"
          % (total_wait / REQUESTS, WRITE_MS))
    print("")
    print("TWO KINDS OF RETRY, AND THEY ARE NOT THE SAME")
    retried = sum(v for k, v in attempts_hist.items() if k > 1)
    print("  retried at all:                 %d" % retried)
    print("  found their own earlier write:  %d  (refused as a duplicate)"
          % server.refusals)
    print("  genuinely applied on a retry:   %d  (nothing had been written)"
          % (retried - server.refusals))
    print("  The first group is the dangerous one, and the unique key is what")
    print("  makes it safe: without it, those %d requests would each have"
          % server.refusals)
    print("  applied twice, and no error would have been raised.")
    print("")
    print("AND THE FAILURE THIS DOES NOT PRICE")
    surfaced = outcomes.get("surfaced", 0)
    print("  requests that ran out of attempts: %d" % surfaced)
    print("  Such a request may or may not have applied - the client never got")
    print("  an answer. Telling the user is correct, but the ambiguity, not the")
    print("  latency, is the expensive part. At these failure rates it takes")
    print("  three consecutive failures, so the count is usually zero; raise")
    print("  the rates at the top of the file to see it.")
    print("  Chapter 09 is about the cost of resolving that ambiguity wrongly.")


if __name__ == "__main__":
    main()

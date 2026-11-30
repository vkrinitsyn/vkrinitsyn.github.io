#!/usr/bin/env python3
"""09-oversell - not whether, but how much.

Chapter 1.09 is about the bill. That the read-decide-write form oversells is
chapter 03's subject and ../03-read-then-write/ shows it. The question this
chapter asks is the one a business asks: how big is it, what does it depend
on, and can anybody work out afterwards what the right number was.

This is a SIMULATION. There is no database. A dict stands for a row; a lock
stands for the storage engine. Three forms of the same decision are run
against the same demand at several concurrency levels:

  read-decide-write   read the quantity, decide outside, write the result
  predicated-update   SET qty = qty - n WHERE qty >= n, one atomic step
  check-constraint    the same, plus a constraint that refuses qty < 0

Run: python3 oversell.py
"""

import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor

STOCK = 100            # units available
DEMAND = 400           # buyers, each wanting one unit
CLIENTS = [1, 2, 4, 8, 16, 32]
THINK = 0.0002         # the application's own work between read and write


class Constraint(Exception):
    """23514: a check constraint refused the write."""


class Stock(object):
    def __init__(self, qty, enforce):
        self.qty = qty
        self.enforce = enforce
        self.lock = threading.Lock()
        self.sold = 0
        self.refused = 0
        self.errors = 0

    # --- form 1: the read and the write are two steps -------------------
    def read(self):
        with self.lock:
            return self.qty

    def write_absolute(self, new):
        with self.lock:
            if self.enforce and new < 0:
                raise Constraint()
            self.qty = new

    # --- form 2: one atomic predicated step -----------------------------
    def take(self, n):
        with self.lock:
            if self.qty < n:
                return 0               # UPDATE 0: refused by the predicate
            self.qty -= n
            return 1


def buyer_rdw(stock, stats):
    seen = stock.read()                # the read
    time.sleep(THINK)                  # the application decides
    if seen < 1:
        stats["refused"] += 1
        return
    try:
        stock.write_absolute(seen - 1)  # the write, carrying the read value
        stats["sold"] += 1
    except Constraint:
        stats["errors"] += 1


def buyer_predicated(stock, stats):
    time.sleep(THINK)
    if stock.take(1):
        stats["sold"] += 1
    else:
        stats["refused"] += 1


FORMS = {
    "read-decide-write": (buyer_rdw, False),
    "predicated-update": (buyer_predicated, False),
    "check-constraint":  (buyer_rdw, True),
}


def run(form, clients):
    buyer, enforce = FORMS[form]
    stock = Stock(STOCK, enforce)
    stats = {"sold": 0, "refused": 0, "errors": 0}
    with ThreadPoolExecutor(max_workers=clients) as pool:
        for _ in range(DEMAND):
            pool.submit(buyer, stock, stats)
    return stock, stats


def main():
    print("stock: %d units   demand: %d buyers, one unit each   think: %.0f us"
          % (STOCK, DEMAND, THINK * 1e6))
    print("")
    print("%-18s %8s %7s %9s %8s %10s %12s" %
          ("form", "clients", "sold", "refused", "errors", "qty left",
           "oversold by"))
    print("-" * 80)

    worst = {}
    for form in ("read-decide-write", "predicated-update", "check-constraint"):
        for clients in CLIENTS:
            stock, s = run(form, clients)
            over = max(0, s["sold"] - STOCK)
            worst.setdefault(form, []).append((clients, s, stock.qty, over))
            print("%-18s %8d %7d %9d %8d %10d %12d" %
                  (form, clients, s["sold"], s["refused"], s["errors"],
                   stock.qty, over))
        print("")

    rdw = worst["read-decide-write"]
    pred = worst["predicated-update"]
    chk = worst["check-constraint"]

    print("the bill")
    print("-" * 80)
    print("1. IT GROWS WITH LOAD, AND IT GROWS FAST.")
    print("   read-decide-write oversold by %d at 1 client and %d at %d."
          % (rdw[0][3], rdw[-1][3], CLIENTS[-1]))
    print("   The defect is not a constant tax on a workload. It is a")
    print("   function of how busy you are, so the worst damage lands on the")
    print("   best trading day.")
    print("")
    print("2. THE QUANTITY LEFT IS NOT EVEN WRONG CONSISTENTLY.")
    print("   final qty by client count: %s"
          % ", ".join(str(r[2]) for r in rdw))
    print("   Each of those is a different wrong answer from the same demand")
    print("   against the same stock. Nothing in the data says which buyers")
    print("   were the ones who should not have been served.")
    print("")
    resurrect = [r for r in rdw if r[2] > 0]
    if resurrect:
        print("   And read the ones above zero again. At %d clients, %d units"
              % (resurrect[0][0], resurrect[0][1]["sold"]))
        print("   were sold from a stock of %d and the counter still says"
              % STOCK)
        print("   there are %d left. A late buyer read %d, decided, and"
              % (resurrect[0][2], resurrect[0][2] + 1))
        print("   wrote an absolute value over a row that others had already")
        print("   driven to zero. Read-decide-write does not only LOSE")
        print("   decrements - it can RESURRECT stock, and the row then")
        print("   invites the next %d oversells on its own." % resurrect[0][2])
        print("   That is the fault that outlives the incident: the oversell")
        print("   ends when demand ends, and the wrong counter does not.")
        print("")
    print("3. THE CONSTRAINT CHANGES THE FAILURE, NOT THE RACE.")
    print("   check-constraint oversold by %d at %d clients, with %d errors."
          % (chk[-1][3], CLIENTS[-1], chk[-1][1]["errors"]))
    print("   The constraint stops the quantity going NEGATIVE and it cannot")
    print("   stop the oversell, because every write it sees is a legal")
    print("   absolute value. A check constraint guards the row; it does not")
    print("   serialise the decision. That distinction is chapter 07, and")
    print("   this is what it costs to miss it.")
    print("")
    print("4. THE PREDICATED UPDATE HAS NOTHING TO REPORT.")
    print("   sold %d, refused %d, qty left %d, at every concurrency above."
          % (pred[-1][1]["sold"], pred[-1][1]["refused"], pred[-1][2]))
    print("   The refusals are the mechanism working: %d buyers were told no,"
          % pred[-1][1]["refused"])
    print("   which is the correct outcome and the one a program can be")
    print("   written against.")

    bad = [r for r in pred if r[1]["sold"] != STOCK or r[2] != 0]
    if bad:
        print("")
        print("UNEXPECTED: the predicated form cannot oversell. If this")
        print("prints, the simulation is wrong, not the chapter.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())

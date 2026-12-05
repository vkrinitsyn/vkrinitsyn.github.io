"""A gated queue: a model, not etcds.

A self-contained model with its own names: two nodes, one of which leads, a
queue `pay` with a definition that asks for two approvals, a table of levels
per group in place of signon's LABAC, and a queue that delivers at least once.
It plays the documented contract only: a message held while the votes come
in, the votes counted by account on the leader, a veto and an override, the
leader changing between two votes, the release as ordered writes, and a
delivery that comes twice because a consumer stopped before acknowledging -
the at-least-once of any queue - beside a consumer that keys its work on the
message key. Nothing here talks to a server.
"""

import json

LEVELS = {"view": 1, "comment": 2, "recommend": 3, "approve": 4,
          "veto": 5, "override": 6}

# group -> level on the queue `pay`; an account's groups are its roles here
GRANTS = {"recommenders": 3, "approvers": 4, "vetoers": 5, "overriders": 6}
ACCOUNTS = {"root": ["root"], "pat": ["producers"], "rae": ["recommenders"],
            "ann": ["approvers"], "bob": ["approvers"], "vic": ["vetoers"],
            "ovi": ["overriders"], "out": []}


class Refused(Exception):
    pass


def level_of(account):
    return max([GRANTS.get(g, 0) for g in ACCOUNTS[account]] + [0])


class Cluster:
    """Records live on a majority, so a new leader reads them as they were."""

    def __init__(self):
        self.leader = "n1"
        self.records = {}      # the leader's records: definitions, waiting
        self.keys = {}         # ordinary replicated keys: the states
        self.queue = []        # messages handed to consumers, not yet acked
        self.writes = []

    def put(self, node, account, key, value):
        hop = "" if node == self.leader else f" (sent on from {node} to {self.leader})"
        try:
            out = self._on_leader(account, key, value)
            print(f"   {account:4} put {key} = {value!r}{hop}: {out}")
        except Refused as e:
            print(f"   {account:4} put {key} = {value!r}{hop}: refused - {e}")

    def _on_leader(self, account, key, value):
        part = key.strip("/").split("/")
        if part[0] == "def":                       # the definition
            if account != "root":
                raise Refused("only root defines")
            d = json.loads(value)
            if d.get("need", 0) < 1:
                raise Refused("need is 1 or more")
            self.records[("def", part[1])] = d
            return "the queue is gated"
        if part[0] == "q":                         # a producer's message
            queue, mkey = part[1], part[3]
            if ("def", queue) not in self.records:
                self.queue.append((queue, mkey, value))
                return "no definition: straight to a consumer"
            if ("wait", queue, mkey) in self.records:
                raise Refused("this key already waits")
            self.records[("wait", queue, mkey)] = {
                "by": account, "value": value, "approved": [],
                "recommended": [], "comments": [], "vetoed_by": None}
            self._show(queue, mkey)
            return "held on the leader, no consumer handed it"
        if part[0] == "vote":                      # a vote on the state key
            return self._vote(account, part[1], part[2], value)
        raise Refused("names nothing")

    def _vote(self, account, queue, mkey, value):
        rec = self.records.get(("wait", queue, mkey))
        if rec is None:
            raise Refused("nothing waits")
        word, _, text = value.partition(" ")
        if word not in LEVELS or word == "view":
            raise Refused("no such vote")
        if level_of(account) < LEVELS[word]:
            raise Refused(f"level {level_of(account)}, {word} needs {LEVELS[word]}")
        need = self.records[("def", queue)]["need"]
        if word == "comment":
            rec["comments"].append({"by": account, "text": text})
            out = "kept, counts for nothing"
        elif word == "recommend":
            if account not in rec["recommended"]:
                rec["recommended"].append(account)
            out = "kept, counts for nothing"
        elif word == "veto":
            rec["vetoed_by"], rec["approved"] = account, []
            out = "vetoed: the approvals dropped"
        elif word == "override":
            if rec["vetoed_by"] is None:
                raise Refused("nothing to lift")
            rec["vetoed_by"] = None
            out = "lifted: the count starts from none"
        else:
            if rec["vetoed_by"]:
                raise Refused(f"vetoed by {rec['vetoed_by']}")
            if account not in rec["approved"]:
                rec["approved"].append(account)
            if len(rec["approved"]) < need:
                self._show(queue, mkey)
                return f"{len(rec['approved'])} of {need}"
            self._release(queue, mkey, rec)
            return f"{need} of {need}: released"
        self._show(queue, mkey)
        return out

    def _show(self, queue, mkey):
        rec = self.records[("wait", queue, mkey)]
        self.keys[f"/vote/{queue}/{mkey}"] = dict(
            need=self.records[("def", queue)]["need"], **rec)

    def _release(self, queue, mkey, rec):
        self.queue.append((queue, mkey, rec["value"]))
        self.writes.append(f"1. into the queue: {mkey} = {rec['value']!r}, as {rec['by']}'s put")
        del self.records[("wait", queue, mkey)]
        self.writes.append("2. the waiting record deleted")
        del self.keys[f"/vote/{queue}/{mkey}"]
        self.writes.append("3. the state key deleted")


def deliver(c, consumers):
    """At least once: a message stays until a consumer acknowledges it."""
    while c.queue:
        for take in consumers:
            if not c.queue:
                break
            msg = c.queue[0]
            if take(msg):
                c.queue.pop(0)                      # the delete that acks


def main():
    c = Cluster()
    print("== root defines the queue pay: two approvals")
    c.put("n1", "ann", "/def/pay", '{"need": 2}')
    c.put("n1", "root", "/def/pay", '{"need": 0}')
    c.put("n1", "root", "/def/pay", '{"need": 2}')

    print("\n== pat puts a payment; its state is shown, nothing reads it to decide")
    c.put("n2", "pat", "/q/pay/p/k1", "pay 100")
    c.put("n1", "pat", "/q/pay/p/k1", "pay 101")
    print(f"   handed to a consumer: {len(c.queue)}")

    print("\n== the votes, each judged by its account's level")
    c.put("n2", "out", "/vote/pay/k1", "comment hello")
    c.put("n2", "rae", "/vote/pay/k1", "approve")
    c.put("n2", "rae", "/vote/pay/k1", "recommend")
    c.put("n2", "ann", "/vote/pay/k1", "approve")
    c.put("n1", "ann", "/vote/pay/k1", "approve")
    c.put("n1", "ann", "/vote/pay/k1", "disapprove")
    c.put("n1", "vic", "/vote/pay/k1", "veto")
    c.put("n1", "bob", "/vote/pay/k1", "approve")
    c.put("n1", "ovi", "/vote/pay/k1", "override")
    c.put("n1", "ann", "/vote/pay/k1", "approve")

    print("\n== n1 stops; n2 leads and reads the records from the majority")
    c.leader = "n2"
    state = c.keys["/vote/pay/k1"]
    print(f"   the state: approved {state['approved']}, vetoed_by {state['vetoed_by']}, "
          f"recommended {state['recommended']}")
    c.put("n2", "bob", "/vote/pay/k1", "approve")
    print("   the release, in order:")
    for w in c.writes:
        print(f"     {w}")
    print(f"   the state key left: {'/vote/pay/k1' in c.keys}")
    c.put("n2", "bob", "/vote/pay/k1", "approve")

    print("\n== a free queue, no definition")
    c.put("n2", "pat", "/q/ledger/p/k7", "note")
    c.queue = [m for m in c.queue if m[0] != "ledger"]

    for name, keyed in (("a consumer that pays on every delivery", False),
                        ("a consumer keyed on the message key", True)):
        print(f"\n== delivery at least once, to {name}")
        c.queue = [("pay", "k1", "pay 100")]
        paid, done, stops = [], set(), {"a": 1}

        def consumer(who):
            def take(msg):
                _, mkey, value = msg
                if keyed and mkey in done:
                    print(f"   {who} takes {mkey}: already done, acked")
                    return True
                paid.append(value)
                done.add(mkey)
                if stops.get(who):
                    stops[who] -= 1
                    print(f"   {who} takes {mkey}: paid, stops before its ack")
                    return False
                print(f"   {who} takes {mkey}: paid, acked")
                return True
            return take

        deliver(c, [consumer("a"), consumer("b")])
        print(f"   payments made: {len(paid)}")


if __name__ == "__main__":
    main()

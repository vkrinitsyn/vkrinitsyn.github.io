"""A sink that files alerts as rows, and a sender laid on top of it.

A model of the argument of chapter 3.17, with its own names and its own
times, counted in ticks. It has no server, no database and no network. The
sink is what the chapter calls shipped: log first, then a row; a row that
cannot be written is a second log line, never an error to the caller; a
repeat of the same key held back for a window; a clear that resolves and
re-arms. The sender is what the chapter calls design: a group wait, a route
by class, one digest per channel, a limit and a retry per channel, a mark on
the row once it is sent, and at least once across a restart.
"""

WINDOW = 4        # ticks a repeat of the same key is held back
GROUP_WAIT = 2    # ticks the first message waits for the rest of a storm
RETRY_CAP = 4     # the longest wait between two tries of one channel


class Sink:
    def __init__(self):
        self.rows = []          # the table: one dict a row
        self.log = []
        self.last = {}          # key -> tick it was last filed
        self.filed = 0
        self.held = 0
        self.db_up = True
        self.listeners = []

    def file(self, now, cls, source, subject, row=None, detail=""):
        key = (source, subject, row)
        seen = self.last.get(key)
        if seen is not None and now - seen < WINDOW:
            self.held += 1
            return "held back"
        self.last[key] = now
        self.log.append(f"t{now} {cls.upper()} [{source}] {subject} {row or ''} {detail}".rstrip())
        if not self.db_up:
            self.log.append(f"t{now} WARN the table cannot be reached - the alert above is in the log only")
            return "in the log only"
        r = {"id": len(self.rows) + 1, "t": now, "cls": cls, "source": source,
             "subject": subject, "row": row, "detail": detail,
             "resolved": None, "sent": set()}
        self.rows.append(r)
        self.filed += 1
        for f in self.listeners:
            f(r)
        return f"row {r['id']}"

    def clear(self, now, source, subject):
        n = 0
        for r in self.rows:
            if r["source"] == source and r["subject"] == subject and r["resolved"] is None:
                r["resolved"] = now
                n += 1
        for k in [k for k in self.last if k[:2] == (source, subject)]:
            del self.last[k]
        return n

    def open_rows(self):
        return [r for r in self.rows if r["resolved"] is None]


class Channel:
    """A service: up or down, and a number of messages a tick it takes."""

    def __init__(self, name, per_tick=1):
        self.name = name
        self.per_tick = per_tick
        self.down_until = -1
        self.busy_wait = 0      # a 'too many' answer, naming a wait
        self.got = []
        self.taken_this_tick = 0

    def post(self, now, text):
        if now < self.down_until:
            return ("down", None)
        if self.busy_wait:
            w, self.busy_wait = self.busy_wait, 0
            return ("busy", w)
        if self.taken_this_tick >= self.per_tick:
            return ("busy", 1)
        self.taken_this_tick += 1
        self.got.append((now, text))
        return ("ok", None)


class Sender:
    ROUTES = {"critical": ["oncall", "ops"], "warning": ["ops"]}

    def __init__(self, sink, channels):
        self.sink = sink
        self.ch = {c.name: c for c in channels}
        self.queue = []             # in memory first: (row, channel)
        self.next_try = {c.name: 0 for c in channels}
        self.wait = {c.name: 1 for c in channels}
        self.first_seen = None
        self.trace = []
        self.stop_after_post = False
        sink.listeners.append(self.take)

    def take(self, r):
        if self.first_seen is None:
            self.first_seen = r["t"]
        for c in self.ROUTES[r["cls"]]:
            if c not in r["sent"]:
                self.queue.append((r, c))

    def tick(self, now):
        for c in self.ch.values():
            c.taken_this_tick = 0
        if self.first_seen is None or now - self.first_seen < GROUP_WAIT:
            return
        by_channel = {}
        for r, c in self.queue:
            by_channel.setdefault(c, []).append(r)
        left = []
        for c, rows in by_channel.items():
            if now < self.next_try[c]:
                left += [(r, c) for r in rows]
                continue
            groups = {}
            for r in rows:
                groups.setdefault((r["source"], r["subject"]), []).append(r)
            text = "; ".join(f"{s}/{j} x{len(g)}" for (s, j), g in groups.items())
            answer, named = self.ch[c].post(now, text)
            if answer == "ok":
                self.trace.append(f"   t{now} {c}: one message - {text}")
                if self.stop_after_post:
                    self.trace.append(f"   t{now} the process stops before it marks the rows")
                    self.queue = []
                    return "stopped"
                for r in rows:
                    r["sent"].add(c)
                self.wait[c] = 1
            else:
                w = named if named else self.wait[c]
                self.next_try[c] = now + w
                self.trace.append(f"   t{now} {c}: {answer}, {len(rows)} row(s) kept, next try t{now + w}")
                if not named:
                    self.wait[c] = min(self.wait[c] * 2, RETRY_CAP)
                left += [(r, c) for r in rows]
        self.queue = left
        if not self.queue:
            self.first_seen = None

    def restart(self):
        """The queue in memory is lost; a row with no mark is sent again."""
        self.queue = []
        self.first_seen = None
        self.stop_after_post = False
        for r in self.sink.rows:
            self.take(r)


def unsent(sink):
    return sum(1 for r in sink.rows
               if set(Sender.ROUTES[r["cls"]]) - r["sent"])


def section(title):
    print(f"\n== {title}")


def main():
    sink = Sink()

    section("the sink logs first, and never fails its caller")
    sink.db_up = False
    print("   file(critical, apply, db1.public.orders, row 9):",
          sink.file(0, "critical", "apply", "db1.public.orders", "9", "fails here"))
    for line in sink.log:
        print("   log:", line)
    sink.db_up = True
    sink.last.clear()

    section("one key, one window: a check that runs every tick")
    for t in range(1, 8):
        print(f"   t{t} file(warning, health, disk):",
              sink.file(t, "warning", "health", "disk", None, "almost full"))
    print(f"   filed {sink.filed}, held back {sink.held}")

    section("the key separates rows and sources")
    print("   recon t.r1:", sink.file(8, "critical", "recon", "db1.public.t", "1"))
    print("   recon t.r2:", sink.file(8, "critical", "recon", "db1.public.t", "2"))
    print("   health t:  ", sink.file(8, "warning", "health", "db1.public.t"))
    print("   recon t.r1:", sink.file(9, "critical", "recon", "db1.public.t", "1"))

    section("a clear resolves, it does not delete, and re-arms")
    print("   clear(health, disk): resolved", sink.clear(10, "health", "disk"), "row(s)")
    print("   rows kept:", len(sink.rows), "- open:", len(sink.open_rows()))
    print("   t11 file(warning, health, disk):",
          sink.file(11, "warning", "health", "disk", None, "almost full again"))
    print(f"   filed {sink.filed}, held back {sink.held}")

    # the sender, laid on top of a fresh sink
    sink = Sink()
    oncall, ops = Channel("oncall"), Channel("ops")
    sender = Sender(sink, [oncall, ops])

    section("a storm: 200 rows of one problem in one tick, then the group wait")
    for i in range(200):
        sink.file(20, "critical", "recon", "db1.public.t", str(i))
    sink.file(20, "warning", "split", "term 41")
    for t in range(20, 24):
        sender.tick(t)
    print("\n".join(sender.trace)); sender.trace.clear()
    print(f"   rows filed: {sink.filed}; messages: oncall {len(oncall.got)}, ops {len(ops.got)}")

    section("a channel down: its own retries, the others unaffected")
    oncall.down_until = 36
    sink.file(30, "critical", "apply", "db1.public.orders", "9")
    sink.file(30, "warning", "meter", "chain")
    for t in range(30, 40):
        sender.tick(t)
    print("\n".join(sender.trace)); sender.trace.clear()
    print("   rows waiting for a channel:", unsent(sink))

    section("a busy answer naming a wait is honoured, and the excess joins the next message")
    ops.busy_wait = 3
    sink.file(40, "warning", "health", "replication lag")
    sink.file(41, "warning", "config", "db2 refused a setting")
    for t in range(40, 47):
        sender.tick(t)
    print("\n".join(sender.trace)); sender.trace.clear()

    section("a restart: the queue in memory is gone, the mark on the row is not")
    sink.file(50, "critical", "recon", "db1.public.u", "5")
    sender.tick(50)
    before = len(ops.got) + len(oncall.got)
    sender.restart()
    for t in range(51, 54):
        sender.tick(t)
    print("\n".join(sender.trace)); sender.trace.clear()
    print("   messages after the restart:", len(ops.got) + len(oncall.got) - before)

    section("delivered, then stopped before the mark: sent twice, never lost")
    sink.file(60, "warning", "health", "disk", None, "almost full")
    sender.stop_after_post = True
    for t in range(60, 63):
        if sender.tick(t) == "stopped":
            break
    sender.restart()
    for t in range(63, 66):
        sender.tick(t)
    print("\n".join(sender.trace)); sender.trace.clear()
    print("   ops got the disk message", sum(1 for _, x in ops.got if "disk" in x), "times;",
          "rows waiting for a channel:", unsent(sink))


if __name__ == "__main__":
    main()

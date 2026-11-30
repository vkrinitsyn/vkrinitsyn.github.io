---
layout: book
book: cap
lang: en
kind: part
part: 1
order: 100
title: "Solving CAP - a practical guide"
short_title: "Solving CAP - a practical guide"
onepage_title: "Part 1. Solving CAP - a practical guide"
permalink: /cap/1/
---

# Part 1. Solving CAP - a practical guide

Theory, confirmed by practice.

A database in production is not the database the theorem is about. The theorem
concerns an arbitrary register under an adversarial network, and it is correct;
production concerns a schema whose writes, counted honestly, hardly overlap.
Four reads for every write - and the writes in that remaining fifth are already
split along a line the business drew long before anyone chose a database: a
user, a tenant, an account, an order. That workload arrives **pre-partitioned**.
The trade-off CAP describes is real and it binds exactly where those boundaries
are crossed, which in a normal schema is a minority of statements rather than
all of them. That is the whole reason resolving it once, for an entire product,
gives away so much more than the theorem ever asked for.

So this part opens with an argument, and the machinery answers to it. What an
operator has to decide is narrower and harder than what the theorem settles: on
this table, how many other machines should a commit wait for, and what happens
to a write when one of them cannot be reached. Twenty-nine chapters answer
that, in the order a reader needs them.

The first five chapters establish the ground the rest stands on. The theorem,
stated precisely enough to stop arguing about it. The real read-write profile,
measured rather than assumed. Then the three letters re-read from the side of
the person using the system, because that is the point at which their textbook
definitions stop being useful. Consistency, to an observer, is not a fresh
number on a screen: it is the guarantee that nobody's committed change is
quietly discarded - and the arbiter of a conflict is the first commit, never a
clock. Availability is not a formal predicate but a service level: a timeout, a
retry, and the judgement that one extra wait is better than an error with a
button on it, while a system that can lose an acknowledged write when a master
changes is disqualified rather than tuned. And partition, last of the three, is
the boundary the business already drew - how to find it in somebody's actual
schema, which tables sit inside it, which three kinds refuse to be split, why
PostgreSQL's own partitioning is a different thing from sharding across zones,
and why a shard set carries redundancy as much as capacity.

Read that way, the three letters stop competing for the same budget. A
transaction needs agreement only with the nodes that could actually conflict
with it, which in a pre-partitioned schema is two - not the cluster. Half the
cluster is for the dictionary that is read constantly and written almost never.
That one observation is what turns "pick two" into a per-table setting, and it
is why the rest of this part can be about microseconds instead of philosophy.

Next, what a working database must not hand over in exchange for being
distributed. A transaction is not a banking feature: it is one atomic decision
across several rows, isolation from whoever else is writing, and a durable point
after which there is no going back - and a bank, with its single balance column,
is the easy case rather than the hard one. A relational schema is not advice
either. Uniqueness, foreign keys, checks and exclusion constraints are business
rules written in a form the database can enforce, and moving them into
application code does not retire the rule; it retires the enforcement and keeps
the rule. From which follows the sentence the whole part turns on: **eventual
consistency is entirely correct until a read becomes an input to a write, or a
constraint has to hold on more than one machine.** Those two conditions, and not
a product-wide ruling made in year one, are what decide what a table is
configured to do. The chapter after them is the invoice for ignoring it - the
double booking, the oversell, the second account with the same e-mail, the write
that was acknowledged and is gone - with each failure matched to the setting
that would have refused it.

Then where the algorithm belongs, which is the design decision this system
actually makes. Not in the application: a shard router, a dual write, a saga, an
outbox and a nightly reconciliation job are business logic rewritten as
infrastructure, once per service and differently each time, and they are where
invariants go to die quietly. And not at the price of the database either: no
fork of the engine, no proxy in front of it, no second copy of the data - an
extension and a server process beside a vanilla PostgreSQL, and a command that
takes them away again.

Only then the mechanism. The ground is laid first - what a node is, who
arbitrates, and who is a member - and then the write path is taken apart
statement by statement and accounted for in microseconds, because every argument
later in the book is a claim about where that time goes. Consistency arrives as
configuration rather than as an architecture, with a procedure for deciding
which table gets which setting, and the three different prices the same cluster
charges for the same commit depending on where its leader happens to be sitting.

The middle of the part is about shape. Transaction boundaries derived at runtime
so that disjoint writes land on different nodes; zones, tiers and shards declared
as rules rather than deployed as a topology; and the protocol that rewrites one
of those rules while the table is being written to, with the invariant it must
never break - never two writers for a shard, never zero. Then the part that a
mutable shape forces on you: a system that can change its own layout has to be
able to prove that the data followed, so copies are re-read, compared by
checksum, voted on and repaired - and the row that nobody can vouch for is
blocked rather than guessed at. Nine defects were found proving that worked, and
231 passing unit tests had caught none of them; both facts get a chapter.

It closes outward: hierarchy, which is where "unbounded scale" stops being a
figure of speech and becomes a nesting rule; writing rows a node does not hold;
commit as an event that reaches analytics engines and queues without a copy of
the data; and the whole public test estate, including a plain account of what it
does not cover.

A reader who finishes this part can configure a cluster for their own data,
predict what each setting will cost, change the shape of a running system, tell
the difference between a divergence and a node that is merely behind - and say,
with numbers, why the application should never have been doing any of it.
Everything in Parts 2 to 5 assumes this vocabulary.

<!-- nav -->
*[up: Solving CAP](../README.md) &middot; [1.01 The theorem, and the trap &rarr;](01-the-theorem-and-the-trap.md)*
<!-- /nav -->

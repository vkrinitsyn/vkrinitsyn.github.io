#!/bin/sh
# 29-table-rule/table-rule.sh - a stored zero and an unset field are the same
# bytes, and the source line is the only thing that tells them apart.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no cluster.
#
# The surface:
#
#   "WHAT IS THIS TABLE'S RULE, AFTER EVERY FALLBACK?" The per-table call
#   returns THE RESOLVED RULE *and* A SOURCE LINE FOR EVERY FIELD THAT CAME
#   FROM A FALLBACK rather than from the table's own row - A TIMEOUT OF
#   THIRTY SECONDS, FROM THE CLUSTER DEFAULT, WITH ZERO STORED. An operator
#   who has to reason about WHICH OF FOUR HUNDRED TABLES WILL BLOCK ON A
#   WRITE needs exactly this and nothing else.
#
# THE FINDING IS IN THE CHAPTER'S OWN EXAMPLE, and it is worth reading twice:
#
#   a timeout of thirty seconds, from the cluster default, WITH ZERO STORED
#
# Thirty is in force. Zero is in the row. Both statements are true at once,
# and an operator reading the stored row sees a zero and concludes "no
# timeout" - which is the opposite of the truth.
#
# Chapter 16 says why: "A FIELD THAT IS NOT SET IN THE ROW IS NOT 'OFF'",
# and the row is an encoded protocol-buffer message. In that encoding A
# SCALAR ZERO AND AN ABSENT FIELD ARE THE SAME BYTES. So:
#
#   THE FORMAT CANNOT EXPRESS "I DELIBERATELY SET THIS TO ZERO."
#
# Which has three consequences, each a phase:
#
#   1  the stored row is not readable as configuration. A zero means
#      "inherited", always, whatever the operator meant.
#   2  the SOURCE LINE is not a convenience - it is the only channel through
#      which "this came from a fallback" can be stated at all.
#   3  a setting whose meaningful value INCLUDES zero cannot be set per
#      table. Whether any such field exists is a question for the field
#      list, and it is the one question an operator should ask before
#      trusting a per-table override.
#
# AND THE SECOND FINDING, which is the claim that makes the whole scheme
# worth it. Chapter 16:
#
#   Change def_sql_timeout_sec in the catalogue and EVERY TABLE THAT NEVER
#   SET timeout_sec CHANGES WITH IT, WITH NO ROW REWRITTEN ANYWHERE.
#
# "No row rewritten anywhere" is checkable and the check is cheap: take a
# digest of every A-module value before and after, and the digests must be
# IDENTICAL while the resolved rules all moved. A build that quietly
# materialised the new default into four hundred rows would pass every test
# about the effective value and fail this one - and it would turn a
# one-row change into a four-hundred-row replication event.
#
# Phases:
#   1  one table's resolved rule, with its source lines
#   2  the zero: stored against effective, which is the finding
#   3  the four layers, as chapter 16 orders them for a table
#   4  change the catalogue default: every table moves, no row is rewritten
#   5  four hundred tables, which is the question the surface was built for
#   6  what is NOT in the rule
#
# Environment:
#
#   NODES    every node, space separated
#   TBL      a table with a rule (created and dropped)
#
# Required, because this book names the call and prints no signature:
#
#   RULE_SQL   the per-table call, with %s for the table. It must return the
#              resolved rule AND a source line per fallback field - that is
#              what the chapter describes and what every phase reads.
#   FIELD      a numeric field of the rule whose cluster default is non-zero,
#              which is what phase 2 needs. The chapter's own example is a
#              timeout of thirty seconds; a field whose default is zero
#              cannot show the trap.
#
# Optional:
#
#   CFG_ZERO   an encoded rule with FIELD explicitly set to zero, if the
#              operator tool can produce one. Phase 2's sharpest reading
#              needs it, and if the tool REFUSES to produce it, that refusal
#              is the finding and should be recorded instead.
#   SET_DEF_SQL  sets the cluster default for FIELD, with %s for the value -
#                phase 4.
#   ALL_RULES_SQL  every table's resolved rule, for phase 5.
#
#   NODES="a b c" TBL=ruledemo RULE_SQL="..." FIELD=timeout_sec ./table-rule.sh
#
# WARNING. Phase 4 changes a cluster default, which affects EVERY table that
# never set that field - the whole point of the phase. On a shared cluster
# that is a cluster-wide configuration change. It is restored at the end.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to a table name}"
: "${RULE_SQL:?set RULE_SQL - this book names the call and prints no signature}"
: "${FIELD:?set FIELD to a numeric rule field whose cluster default is non-zero}"
CFG_ZERO="${CFG_ZERO:-}"
SET_DEF_SQL="${SET_DEF_SQL:-}"
ALL_RULES_SQL="${ALL_RULES_SQL:-}"

H0="$(echo "$NODES" | awk '{print $1}')"
say() { echo ""; echo "=== $*"; }
qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

rule_of() {
    # shellcheck disable=SC2059
    qt "$H0" "$(printf "$RULE_SQL\n" "$1")"
}

stored_row() {
    qt "$H0" "select coalesce(max(value), '<no row>') from public.yt_config
               where module = 'A' and name like '%.' || '$1'"
}

# A digest over every A-module value, for phase 4's "no row rewritten".
a_digest() {
    qt "$1" "select md5(string_agg(module || name || value, '|' order by module, name))
               from public.yt_config where module = 'A'"
}

say "0. the module, and why this call exists"
cat <<'TXT'
  From chapter 29's letter table:

    A   the per-table rule of chapters 16 to 21, AS AN ENCODED VALUE
        travels: with its table's own database      leader-only: yes

  "As an encoded value" is the whole reason this directory is necessary.
  The row is a base64 protocol buffer - chapter 16 shows them as
  CggSAhACGgIQAQ== - so THE STORED ROW IS NOT READABLE BY A HUMAN AND NOT
  QUERYABLE BY SQL. The resolved-rule call is not a convenience over the
  row; for most purposes it is the only way to read the row at all.

  And the operator's actual question, which the chapter states exactly:

    An operator who has to reason about WHICH OF FOUR HUNDRED TABLES WILL
    BLOCK ON A WRITE needs exactly this and nothing else.
TXT

say "1. one table's resolved rule, with its source lines"
psql -X -q -h "$H0" <<SQL >/dev/null 2>&1
drop table if exists $TBL;
create table $TBL (id bigint primary key, n int);
SQL
sleep 3
echo "  a table with NO rule of its own:"
echo "    stored row: $(stored_row "$TBL")"
echo "    resolved:"
rule_of "$TBL" | sed 's/^/      /'
echo ""
cat <<'TXT'
  Every field here came from a fallback, so EVERY field should carry a
  source line. That is the strongest version of the assertion and the
  cheapest to make: on a table with no row of its own, a field WITHOUT a
  source line is a field whose provenance the surface cannot state.

  Count them. Fields in the resolved rule should equal source lines, exactly,
  for this table.
TXT

say "2. the zero - stored against effective"
cat <<TXT
  The chapter's example: "a timeout of thirty seconds, FROM THE CLUSTER
  DEFAULT, WITH ZERO STORED."

  Reading $FIELD both ways:
TXT
echo ""
echo "    stored row (encoded, so unreadable as configuration):"
echo "      $(stored_row "$TBL")"
echo "    resolved $FIELD, and its source:"
rule_of "$TBL" | grep -i "$FIELD" | sed 's/^/      /'
echo ""
cat <<'TXT'
  Now the part that cannot be fixed by a better surface. The row is a
  protocol buffer, and in that encoding A SCALAR ZERO AND AN ABSENT FIELD
  ARE THE SAME BYTES. So the format cannot express:

    "I deliberately set this to zero."

  Three consequences:

    THE STORED ROW IS NOT READABLE AS CONFIGURATION. A zero means
    "inherited", always, whatever the operator meant by writing it.

    THE SOURCE LINE IS NOT A CONVENIENCE. It is the only channel through
    which "this came from a fallback" can be stated at all, because the
    bytes cannot carry the distinction.

    A FIELD WHOSE MEANINGFUL VALUE INCLUDES ZERO CANNOT BE SET PER TABLE.
    Whether any such field exists is a question for the field list, and it
    is the one question an operator should ask before trusting a per-table
    override.
TXT
echo ""
if [ -n "$CFG_ZERO" ]; then
    echo "  writing a rule with $FIELD explicitly zero:"
    psql -X -q -h "$H0" -v tbl="$TBL" -v cfg="$CFG_ZERO" <<'SQL' 2>&1 | sed 's/^/    /'
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;
SQL
    sleep 3
    echo "  resolved $FIELD now:"
    rule_of "$TBL" | grep -i "$FIELD" | sed 's/^/    /'
    echo ""
    echo "  If this reads as the cluster default WITH a source line, the"
    echo "  zero was indistinguishable from unset - confirmed, from the"
    echo "  outside. If it reads as zero with no source line, the encoding"
    echo "  does carry the distinction somehow, and that is worth knowing:"
    echo "  it would mean an explicit-presence wrapper, which is the"
    echo "  standard fix and which the chapter does not mention."
else
    echo "  CFG_ZERO unset, so the sharpest reading is unavailable."
    echo ""
    echo "  Try to produce one with the operator tool. IF THE TOOL REFUSES"
    echo "  to set the field to zero, THAT REFUSAL IS THE FINDING - it means"
    echo "  the gap is known and guarded at the one place that can guard it,"
    echo "  which is the same shape as chapter 27's flag being refused"
    echo "  without its two companions. Record the refusal's wording."
fi

say "3. the four layers, as chapter 16 orders them for a table"
cat <<'TXT'
  "The effective value is the first of these that is present: THE TABLE'S
  OWN ROW, then THE DATABASE'S OVERRIDE, then THE CATALOGUE DEFAULT, then
  THE COMPILED-IN DEFAULT."

  FOUR layers, and note this is NOT the five-layer ladder of
  ex/p1/29-effective-value/ - that one is for cluster knobs and includes a
  session setting. Two ladders, two kinds of setting, and a test that uses
  one list for both will misread one of them.

  The ladder experiment belongs to the other directory; what is specific
  here is that each layer must be NAMED in the source line, and the names
  must be distinguishable. A source line that says only "default" cannot
  tell the catalogue default from the compiled-in one - and those are
  operationally different things: one is editable and one needs a release.
TXT
echo ""
echo "  the source names this surface actually emits:"
rule_of "$TBL" | sed 's/^/    /'
echo ""
echo "  Four distinct source names should be possible. If only two appear"
echo "  across every table in phase 5, the surface is collapsing layers."

say "4. the catalogue default: every table moves, no row is rewritten"
if [ -z "$SET_DEF_SQL" ]; then
    cat <<'TXT'
  skipped - needs SET_DEF_SQL.

  What a run would do, and it is the cheapest high-value check in the
  chapter:

    1  digest every A-module value, cluster-wide
    2  change the cluster default for FIELD
    3  read several tables' resolved rules - all that never set FIELD must
       have MOVED
    4  digest again - IT MUST BE IDENTICAL

  Step 4 is the assertion. "Change def_sql_timeout_sec in the catalogue and
  every table that never set timeout_sec changes with it, WITH NO ROW
  REWRITTEN ANYWHERE."

  A build that quietly materialised the new default into four hundred rows
  would pass every test about the effective value and fail this one - and it
  would turn a one-row change into a four-hundred-row replication event, on
  a leader-only module, with a per-table rule that travels with its own
  database. That is a configuration change that could take a cluster down.
TXT
else
    echo "  digest of every A-module value, per node, before:"
    for h in $NODES; do printf "    %-14s %s\n" "$h" "$(a_digest "$h")"; done
    echo ""
    echo "  resolved $FIELD, before:"
    rule_of "$TBL" | grep -i "$FIELD" | sed 's/^/    /'
    echo ""
    echo "  changing the cluster default:"
    # shellcheck disable=SC2059
    psql -X -q -h "$H0" -c "$(printf "$SET_DEF_SQL\n" 77)" 2>&1 | sed 's/^/    /'
    sleep 5
    echo ""
    echo "  resolved $FIELD, after - must have moved to 77:"
    rule_of "$TBL" | grep -i "$FIELD" | sed 's/^/    /'
    echo ""
    echo "  digest after - MUST BE IDENTICAL to before:"
    for h in $NODES; do printf "    %-14s %s\n" "$h" "$(a_digest "$h")"; done
    echo ""
    echo "  Any digest that changed means rows were rewritten. Restore the"
    echo "  default before reading anything else."
fi

say "5. four hundred tables - the question the surface was built for"
if [ -z "$ALL_RULES_SQL" ]; then
    cat <<'TXT'
  skipped - needs ALL_RULES_SQL.

  The chapter's framing is an operator with FOUR HUNDRED TABLES asking which
  will block on a write. That is a question about the WHOLE SET, and three
  things only a full listing can answer:

    which tables have a rule of their own at all - and the answer is
      usually "a handful", which means the cluster default decides the
      behaviour of nearly everything

    whether any table's resolved rule has a field WITHOUT a source line and
      WITHOUT a stored value, which would be a field the surface cannot
      account for

    how many distinct source names appear across the whole set - phase 3's
      collapse check, which needs the set to be meaningful

  And the practical one: a single table's rule read in isolation tells an
  operator nothing about whether it is TYPICAL. The surface answers the
  per-table question well and the chapter claims no more than that; the
  fleet-wide question needs the listing.
TXT
else
    echo "  every table's resolved rule:"
    qt "$H0" "$ALL_RULES_SQL" | head -30 | sed 's/^/    /'
    echo "    ... $(qt "$H0" "$ALL_RULES_SQL" | wc -l | tr -d ' ') row(s)"
    echo ""
    echo "  tables with a stored A-module row of their own:"
    qt "$H0" "select count(*) from public.yt_config where module = 'A'" \
        | sed 's/^/    /'
    echo ""
    echo "  The second number is usually far smaller than the first, which"
    echo "  is the scheme working as intended - and also means the cluster"
    echo "  default decides the behaviour of nearly every table, so phase"
    echo "  4's check matters more than it looks."
fi

say "6. what is NOT in the rule"
cat <<'TXT'
  Worth stating, because an operator will look here for things that live
  elsewhere, and finding nothing is not the same as the setting being off:

    the zone map and the shard groups      modules Z and G, and - the one
                                           thing chapter 29 says an operator
                                           could be harmed by not knowing -
                                           NEITHER IS LEADER-RESTRICTED,
                                           while the commit levels and the
                                           roster are
    the roster                             module N
    key material                           module K, named by other rows
    the object store's settings            module B, one row per setting
    which databases are replicated         module U
    the feed, tracing, reconciliation      module F, small maps by prefix
    the runtime state                      the runtime letters, computed per
                                           call and never stored

  So "the table's rule" is modules A plus the catalogue, and a question
  about placement is answered in Z and G - on a module any node may write.
  An operator checking why a table moved should look there and should know
  that the write need not have come from the leader.
TXT

say "cleanup"
echo "  drop table $TBL, remove its A-module row, and RESTORE THE CLUSTER"
echo "  DEFAULT if phase 4 changed it - that one affects every table that"
echo "  never set $FIELD, which is most of them."
echo ""

#!/usr/bin/env python3
# 06-template-merge - the merge, as a model.
#
# A port of two functions of the crate, and of nothing else:
#
#   schema_guard/src/table.rs    Table::merge_from       - the merge itself
#   schema_guard/src/schema.rs   Schema::resolve_templates - the order a list
#                                                            is applied in
#   schema_guard/src/security.rs Security::of_child      - the path rewrite
#
# It has no database, no YAML parser and no part of the product in it. The two
# declarations it works on are TRANSCRIBED from S1_0__fields.yaml and
# S2_0__list.yaml beside it, by hand; a transcription can be stale, and the
# assertions at the end are what a later reader should run first.
#
#   python3 merge.py            # needs nothing, takes no arguments
#
# What it is evidence about: the chapter's derived claim that a list of several
# templates does not read the way the key does - the first name listed wins a
# collision while the last supplies the leading columns. It is not evidence
# about the crate's code.

from copy import deepcopy

RULE = "-" * 70


# ---------------------------------------------------------------- the model
# A table is a dict. Only the keys the merge touches are modelled, plus the
# four it does not, which are here to be shown unchanged.
#
# merge_from, field for field as table.rs has it:
#
#   columns   template's first; the child's overriding BY NAME, in the
#             template's position; otherwise appended
#   triggers  the same rule, matched by trigger name
#   grant     the template's, then the child's, appended - no deduplication
#   owner, description, sql, constraint
#             the template's, and only when the child's is empty
#   security  the template's when the child has none, with its path rewritten
#             to the child (of_child)
#   data, data_file, transaction, labelAdmin
#             not merged at all - no line of merge_from mentions them

MERGED_SCALARS = ["owner", "description", "sql", "constraint"]
NOT_MERGED = ["data", "data_file", "transaction", "labelAdmin"]


def merge_named(template_list, child_list):
    """template.rs's OrderedHashMap merge: append the template's, then let the
    child's override in place by name or be appended."""
    out = []
    index = {}
    for item in template_list:
        index[item["name"]] = len(out)
        out.append(deepcopy(item))
    for item in child_list:
        if item["name"] in index:
            out[index[item["name"]]] = deepcopy(item)
        else:
            index[item["name"]] = len(out)
            out.append(deepcopy(item))
    return out


def of_child(path, template, child):
    """security.rs of_child: a step of two or three names whose table part is
    the template's becomes that step on the child; one name alone stands."""
    out = []
    for step in path:
        names = step.strip().split(".")
        if len(names) == 2 and names[0] == template:
            out.append("%s.%s" % (child, names[1]))
        elif len(names) == 3 and names[1] == template:
            out.append("%s.%s" % (child, names[2]))
        else:
            out.append(step)
    return out


def merge_from(table, template):
    table["columns"] = merge_named(template.get("columns", []),
                                   table.get("columns", []))
    table["triggers"] = merge_named(template.get("triggers", []),
                                    table.get("triggers", []))
    table["grant"] = list(template.get("grant", [])) + list(table.get("grant", []))
    for field in MERGED_SCALARS:
        if not table.get(field) and template.get(field):
            table[field] = template[field]
    if table.get("security") is None and template.get("security") is not None:
        table["security"] = {
            "alias": template["security"].get("alias"),
            "schemaPath": of_child(template["security"]["schemaPath"],
                                   template["name"], table["name"]),
        }
    # and nothing for NOT_MERGED


def resolve(document):
    """schema.rs resolve_templates: for each table that names templates, look
    each one up in this document, refuse what is not a template or not there,
    then merge them in list order."""
    by_name = {t["name"]: t for t in document}
    out = []
    for table in document:
        table = deepcopy(table)
        for ref in table.get("template", []):
            name = ref.split(".")[-1]
            if name not in by_name:
                raise KeyError("SG-E033 %s references template '%s' which does"
                               " not exist" % (table["name"], ref))
            if not by_name[name].get("is_template"):
                raise KeyError("SG-E032 %s references '%s' as template, but it"
                               " is not marked as template: true"
                               % (table["name"], ref))
            merge_from(table, by_name[name])
        out.append(table)
    return out


def deployed(document):
    """every path that creates something steps over a template"""
    return [t for t in document if not t.get("is_template")]


# ------------------------------------------- S1_0__fields.yaml, transcribed
FIELDS = [
    {
        "name": "audit_t", "is_template": True,
        "owner": "postgres",
        "description": "every child of this template gets this comment",
        "sql": "tablespace pg_default",
        "constraint": "CHECK (changed_by <> '')",
        "columns": [
            {"name": "id", "type": "serial", "primaryKey": True},
            {"name": "changed_by", "type": "varchar(80)", "index": True},
            {"name": "changed_at", "type": "timestamp", "defaultValue": "now()"},
        ],
        "triggers": [{"name": "tr_stamp", "event": "before update"}],
        "grant": ["select: reader"],
        "transaction": "table", "labelAdmin": "audit_admin",
        "data": ["the template's own row"], "data_file": None,
    },
    {
        "name": "plain", "template": ["audit_t"],
        "columns": [{"name": "note", "type": "text"}],
    },
    {
        "name": "loud", "template": ["audit_t"],
        "owner": "postgres",
        "description": "the child's own comment, so the template's is not used",
        "sql": "with (fillfactor = 70)",
        "constraint": "CHECK (changed_by <> 'nobody')",
        "columns": [
            {"name": "changed_by", "type": "varchar(200)"},
            {"name": "note", "type": "text"},
        ],
        "triggers": [{"name": "tr_stamp", "event": "after update"}],
        "grant": ["select: reader", "insert: writer"],
    },
]

# --------------------------------------------- S2_0__list.yaml, transcribed
LIST = [
    {
        "name": "base_table", "is_template": True,
        "columns": [
            {"name": "id", "type": "serial", "primaryKey": True},
            {"name": "created_at", "type": "timestamp", "defaultValue": "now()"},
            {"name": "updated_at", "type": "timestamp"},
        ],
        "grant": ["all: app_user"],
    },
    {
        "name": "audit_template", "is_template": True,
        "columns": [{"name": "changed_by", "type": "varchar(80)"}],
    },
    {
        "name": "users", "template": ["base_table"],
        "columns": [
            {"name": "email", "type": "varchar(255)"},
            {"name": "name", "type": "varchar(100)"},
        ],
    },
    {
        "name": "orders", "template": ["tmpl2.base_table", "audit_template"],
        "columns": [{"name": "total", "type": "numeric(10,2)"}],
    },
]


def names(items):
    return ", ".join(i["name"] for i in items)


def part(n, title):
    print()
    print("=" * 70)
    print("PART %d - %s" % (n, title))
    print("=" * 70)
    print()


# ------------------------------------------------------------------- output
f = {t["name"]: t for t in resolve(FIELDS)}

part(1, "one template, two children, field by field")

print("  declared: %s" % names(FIELDS))
print("  created:  %s" % names(deployed(FIELDS)))
print("            a template is not a table on any deploy path, so the")
print("            database cannot say that either child came from one")
print()
print("  plain declares one column and nothing else. loud declares its own")
print("  owner, description, sql, constraint, one overriding column and one")
print("  overriding trigger.")
print()


def field(label, note=None):
    print("  %s" % label)
    print("  " + RULE)
    print("    plain  %s" % show(f["plain"], label))
    print("    loud   %s" % show(f["loud"], label))
    if note:
        for line in note:
            print("           %s" % line)
    print()


def show(table, label):
    if label == "columns":
        return names(table["columns"])
    if label == "triggers":
        return ", ".join("%s (%s)" % (t["name"], t["event"])
                         for t in table["triggers"])
    if label == "grant":
        return " + ".join(table["grant"])
    return str(table.get(label))


field("columns", ["^ one list, same order, on both children. loud's",
                  "  changed_by replaced the template's entry IN PLACE, so",
                  "  the child keeps the template's column order."])
field("triggers", ["^ matched by trigger name, the child's definition wins."])
field("grant", ["^ two identical `select: reader` entries on loud: grants",
                "  are the template's then the child's, appended, and",
                "  nothing is deduplicated."])
for name in MERGED_SCALARS:
    field(name)
print("  The four above come down only when the child set none, so plain")
print("  reads the template's and loud reads its own.")
print()
print("  and the index: changed_by carries index: true on the template, and")
print("  index/partition_by/defaultValue/encrypted are fields of the COLUMN,")
print("  so they ride the merged column:")
for child in ("plain", "loud"):
    col = [c for c in f[child]["columns"] if c["name"] == "changed_by"][0]
    print("    %-6s changed_by  index=%-5s type=%s"
          % (child, col.get("index", False), col["type"]))
print("  loud overrode the whole column, so it took the index off with it -")
print("  an override is a replacement, not a patch.")

part(2, "the four declarations a template does not hand down")

print("  on the template:")
for field in NOT_MERGED:
    print("    %-12s %s" % (field, FIELDS[0].get(field)))
print()
print("  on the children, after the merge:")
for child in ("plain", "loud"):
    print("    %-6s %s" % (child,
                           ", ".join("%s=%s" % (k, f[child].get(k))
                                     for k in NOT_MERGED)))
print()
print("  Nothing is wrong with the file and nothing reaches either child.")
print("  Dictionary rows on a template are the surprise of the set: `data`")
print("  parses, validates, and is dropped on the floor by the merge.")

part(3, "a list of two templates: the sample's own order")

l = {t["name"]: t for t in resolve(LIST)}
print("  declared: template: [tmpl2.base_table, audit_template]   (on orders)")
print()
print("  users  (one template)   %s" % names(l["users"]["columns"]))
print("  orders (two templates)  %s" % names(l["orders"]["columns"]))
print()
print("  The list is applied in order and EACH merge puts the incoming")
print("  template's columns in front, so the result is the reverse of the")
print("  list: audit_template was named second and leads.")
print()
print("  step by step, as resolve_templates runs it:")
step = deepcopy([t for t in LIST if t["name"] == "orders"][0])
print("    as declared")
print("      %s" % names(step["columns"]))
for ref in step["template"]:
    tmpl = {t["name"]: t for t in LIST}[ref.split(".")[-1]]
    merge_from(step, tmpl)
    print("    after merge_from(%s)" % tmpl["name"])
    print("      %s" % names(step["columns"]))
print()
print("  grant on orders: %s" % (l["orders"]["grant"] or "[]"))
print("  base_table's `all: app_user` came down; audit_template declares none.")

part(4, "so what wins what, on a list of three")

three = [
    {"name": "a_t", "is_template": True,
     "columns": [{"name": "k", "type": "from a_t"}, {"name": "a", "type": "int"}]},
    {"name": "b_t", "is_template": True,
     "columns": [{"name": "k", "type": "from b_t"}, {"name": "b", "type": "int"}]},
    {"name": "c_t", "is_template": True,
     "columns": [{"name": "k", "type": "from c_t"}, {"name": "c", "type": "int"}]},
    {"name": "child", "template": ["a_t", "b_t", "c_t"],
     "columns": [{"name": "own", "type": "int"}]},
    {"name": "child_k", "template": ["a_t", "b_t", "c_t"],
     "columns": [{"name": "k", "type": "the child's own"}]},
]
r = {t["name"]: t for t in resolve(three)}
print("  template: [a_t, b_t, c_t], each declaring a column `k`")
print()
print("  child   (declares `own`)  order: %s" % names(r["child"]["columns"]))
print("          k came from:            %s"
      % [c for c in r["child"]["columns"] if c["name"] == "k"][0]["type"])
print("  child_k (declares `k`)    order: %s" % names(r["child_k"]["columns"]))
print("          k came from:            %s"
      % [c for c in r["child_k"]["columns"] if c["name"] == "k"][0]["type"])
print()
print("  Two rules, pulling opposite ways, out of one loop:")
print("    collisions    the child beats every template; the template named")
print("                  FIRST beats those after it")
print("    column order  the REVERSE of the list - the template named LAST")
print("                  supplies the leading columns")
print()
print("  Reading `template: [a, b, c]` as `a, then b, then c` gets the")
print("  precedence right and the order backwards. Nothing in either")
print("  repository documents a list at all, and no test covers one.")

part(5, "the one declaration that is rewritten rather than copied")

sec = [
    {"name": "orders_t", "is_template": True,
     "columns": [{"name": "dept", "type": "text"}],
     "security": {"alias": "dept", "schemaPath": ["orders_t.dept"]}},
    {"name": "orders_2025", "template": ["orders_t"]},
    {"name": "orders_2026", "template": ["orders_t"]},
]
s = {t["name"]: t for t in resolve(sec)}
print("  %-18s schemaPath: %s" % ("on the template",
                                 sec[0]["security"]["schemaPath"]))
for child in ("orders_2025", "orders_2026"):
    print("  %-18s schemaPath: %s"
          % ("on " + child, s[child]["security"]["schemaPath"]))
print()
print("  A row-security declaration names a path through the schema by table")
print("  and column, and a template is not a table - so a straight copy")
print("  would give every child a path to nothing. A step naming the")
print("  template's own table becomes that step on the child. A step naming")
print("  any other table is left alone, and a bare column name stands.")
print()
print("  This part is the one with a test behind it: two named cases in the")
print("  crate's row-security tests, which `cargo test` runs in CI. The rest")
print("  of this program has none - see the README.")

# ----------------------------------------------------------------- the gate
assert names(deployed(FIELDS)) == "plain, loud"
assert names(f["plain"]["columns"]) == "id, changed_by, changed_at, note"
assert names(f["loud"]["columns"]) == "id, changed_by, changed_at, note"
assert [c for c in f["loud"]["columns"]
        if c["name"] == "changed_by"][0]["type"] == "varchar(200)"
assert "index" not in [c for c in f["loud"]["columns"]
                       if c["name"] == "changed_by"][0]
assert f["plain"]["grant"] == ["select: reader"]
assert f["loud"]["grant"] == ["select: reader", "select: reader", "insert: writer"]
assert f["plain"]["description"] == FIELDS[0]["description"]
assert f["loud"]["description"] != FIELDS[0]["description"]
assert all(f["plain"].get(k) is None for k in NOT_MERGED)
assert names(l["orders"]["columns"]) == "changed_by, id, created_at, updated_at, total"
assert names(l["users"]["columns"]) == "id, created_at, updated_at, email, name"
assert names(r["child"]["columns"]) == "k, c, b, a, own"
assert [c for c in r["child"]["columns"]
        if c["name"] == "k"][0]["type"] == "from a_t"
assert s["orders_2025"]["security"]["schemaPath"] == ["orders_2025.dept"]
print()
print("all assertions passed")

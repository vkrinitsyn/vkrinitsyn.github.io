# Parked figures

Drawn, correct, and with no chapter to sit in. `build.py --check` does not scan
this directory, so nothing here is reported as an orphan.

Both of these were drawn for the first draft of chapter 30, before that chapter
was rewritten as a brief restatement of `00-part.md` plus the detail on the
four parts that follow. The rewrite carries no figures by decision, and both of
these are Part 1 syntheses rather than anything a single earlier chapter could
host without quoting numbers its reader has not met yet.

- `p1-30-price-list.svg` - the write-cost half of the price list plotted
  against sequential remote round trips, from 2.577 ms at `nodes=0` to 44.08 ms
  for three statements at `half`, with chapter 01's 1.46 ms-a-hop fit drawn
  through it and the six estates behind the whole list named underneath. It
  carries the rule that figures from different rigs may be read side by side
  but not added. The values span chapters 01, 14, 18, 22 and 24, which is why
  no one of them is its home.
- `p1-30-three-lists.svg` - the whole of Part 1 as shipped, designed, and not
  built, each entry tagged with the chapters that cover it.

To bring one back, move it up to `img/` and reference it from a chapter with an
`<img>` tag, as PLAN.md section 6 requires.

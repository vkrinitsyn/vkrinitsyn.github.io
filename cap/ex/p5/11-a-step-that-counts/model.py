"""An approval step as yui's no-code plan describes it, played out on one request.

A model written for the book. Nothing here is yui's code: the plan's approval
step is design, and no executor, gate or step exists in yui 0.4.1. The rules
modelled are the chapter's (5.11): a step needs N approve events from members
of named groups within a deadline, refuses the requester's own vote, and uses
one scale of six actions, each level including the ones below it -
1 view, 2 comment, 3 recommend, 4 approve, 5 veto, 6 override a veto.
To approve is only to approve; a veto voids the count and ends the step; an
override of a veto opens the voting again with the count from zero; level 0
denies everything. The people, groups and levels are this program's own.
"""

ACTIONS = {"view": 1, "comment": 2, "recommend": 3, "approve": 4, "veto": 5, "override": 6}


class Step:
    def __init__(self, required, groups, requester, deadline, self_approval=False):
        self.required, self.groups, self.requester = required, set(groups), requester
        self.deadline, self.self_approval = deadline, self_approval
        self.state, self.approvals, self.log = "waiting", set(), []

    def act(self, t, who, level, groups, action, reason=""):
        need = ACTIONS[action]
        if t > self.deadline and self.state == "waiting":
            self.state = "past its deadline"
        if level < need:
            return self._say(t, who, action, "refused: level %d is under %d" % (level, need))
        if action in ("approve", "veto", "override") and not (self.groups & set(groups)):
            return self._say(t, who, action, "refused: in none of %s" % sorted(self.groups))
        if who == self.requester and action == "approve" and not self.self_approval:
            return self._say(t, who, action, "refused: the requester's own vote")
        if action == "override":
            if self.state != "vetoed":
                return self._say(t, who, action, "refused: there is no veto to override")
            self.state, self.approvals = "waiting", set()
            return self._say(t, who, action, "the voting opens again, count 0 of %d" % self.required)
        if self.state != "waiting":
            return self._say(t, who, action, "refused: the step is %s" % self.state)
        if action == "veto":
            self.state, self.approvals = "vetoed", set()
            return self._say(t, who, action, "vetoed (%s): the count is void, the step ends" % reason)
        if action == "approve":
            self.approvals.add(who)
            n = len(self.approvals)
            if n >= self.required:
                self.state = "approved"
                return self._say(t, who, action, "counted, %d of %d: approved" % (n, self.required))
            return self._say(t, who, action, "counted, %d of %d" % (n, self.required))
        return self._say(t, who, action, "recorded, not counted")

    def _say(self, t, who, action, what):
        line = "t=%6d  %-6s %-9s -> %s" % (t, who, action, what)
        self.log.append(line)
        print(line)


def main():
    day = 86400
    print("a step: 2 approve events from 'finance' within %d s; the requester may not approve" % day)
    s = Step(required=2, groups=["finance"], requester="rita", deadline=day)
    #         t      who      level groups                 action
    s.act(10,    "rita",  4, ["finance"],             "approve")
    s.act(20,    "sam",   3, ["finance"],             "approve")
    s.act(30,    "sam",   3, ["finance"],             "recommend")
    s.act(40,    "ann",   4, ["finance"],             "approve")
    s.act(50,    "vic",   5, ["audit"],               "veto", "no budget")
    s.act(60,    "vic",   5, ["finance", "audit"],    "veto", "no budget")
    s.act(70,    "ben",   4, ["finance"],             "approve")
    s.act(80,    "olga",  6, ["finance"],             "override")
    s.act(90,    "ann",   4, ["finance"],             "approve")
    s.act(100,   "ben",   4, ["finance"],             "approve")
    s.act(110,   "zed",   0, [],                      "view")
    print("the step ends:", s.state)

    print("a second step, nobody acting in time:")
    s2 = Step(required=2, groups=["finance"], requester="rita", deadline=day)
    s2.act(day + 1, "ann", 4, ["finance"], "approve")
    print("the step ends:", s2.state)


if __name__ == "__main__":
    main()

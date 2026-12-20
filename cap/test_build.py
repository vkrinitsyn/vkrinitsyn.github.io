#!/usr/bin/env python3
# python3 cap/test_build.py: cap/build.py's rule that no page names a private repository's path or links
# to one - what it finds, what it leaves (a public repository's path, an installed binary's, a name alone).
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build  # noqa: E402


class PrivatePaths(unittest.TestCase):
    def hits(self, text, extra=()):
        return [p for _, p in build.private_paths(text, build.private_re(list(extra)))]

    def test_a_private_repositorys_path_is_found_with_its_line(self):
        text = "intro\n- `ytserv/src/a.rs:12` - the gate\n- `yt-cluster/notes.md` §2\n"
        self.assertEqual(build.private_paths(text, build.private_re([])),
                         [(2, "ytserv/src/a.rs:12"), (3, "yt-cluster/notes.md")])

    def test_a_link_to_a_private_repository_is_found(self):
        self.assertEqual(self.hits("see https://github.com/someone/ytproxy for it"), ["github.com/someone/ytproxy"])

    def test_public_paths_and_bare_names_are_left(self):
        for text in ["`yt-cluster-lite/tests/topology/32_schema_change.sh`", "/usr/local/bin/yt-cluster/ytserv",
                     "ytproxy enters the role", "the image `dbinvent/yt:1.21`", "`ytpgc/src/yt_cluster.c`",
                     "https://github.com/DBinvent/yt-cluster-lite", "`etcd/agent.md`"]:
            self.assertEqual(self.hits(text), [], text)

    def test_more_names_come_from_the_environment(self):
        self.assertEqual(self.hits("`other-repo/src/x.rs`"), [])
        self.assertEqual(self.hits("`other-repo/src/x.rs`", ["other-repo"]), ["other-repo/src/x.rs"])

    def test_the_book_as_it_stands_names_none(self):
        ck = build.Checker()
        ck.private()
        self.assertEqual(ck.problems, 0)


if __name__ == "__main__":
    unittest.main()

"""daily_release.py: when the day's run releases, and that it presses, waits, merges and publishes in order."""

import unittest
from unittest.mock import patch

import daily_release as d

NEW = {"kind": "new", "slug": "a"}
FIX = {"kind": "fixed", "slug": "b"}
BETTER = {"kind": "improved", "slug": "c"}


def done(name, conclusion="success", run_id=1):
    return {"id": run_id, "name": name, "status": "completed", "conclusion": conclusion,
            "html_url": f"https://example/{name}"}


PR = {"number": 7, "title": "Release v2.5.0", "html_url": "https://example/pr/7", "draft": False,
      "head": {"sha": "abc"}}


class Plan(unittest.TestCase):
    def test_bump(self):
        self.assertEqual(d.bump_for([FIX, BETTER]), "patch")
        self.assertEqual(d.bump_for([FIX, NEW]), "minor")

    def test_nothing_waiting_skips(self):
        with patch.object(d.changelog, "pending", return_value=[]), \
             patch.object(d, "footage_problem") as footage:
            self.assertEqual(d.plan()["action"], "skip")
            footage.assert_not_called()

    def test_stale_footage_blocks(self):
        with patch.object(d.changelog, "pending", return_value=[FIX]), \
             patch.object(d, "footage_problem", return_value="No rendered.json yet"):
            p = d.plan()
        self.assertEqual(p["action"], "blocked")
        self.assertIn("No rendered.json yet", p["reason"])

    def test_release(self):
        with patch.object(d.changelog, "pending", return_value=[NEW, FIX]), \
             patch.object(d, "footage_problem", return_value=None), \
             patch.object(d, "next_version", return_value="2.5.0") as nv:
            p = d.plan()
        nv.assert_called_once_with("minor")
        self.assertEqual((p["action"], p["bump"], p["version"]), ("release", "minor", "2.5.0"))


class Run(unittest.TestCase):
    def setUp(self):
        self.calls = []
        go = {"action": "release", "entries": [NEW], "bump": "minor", "version": "2.5.0", "reason": "1 waiting"}
        for target, value in (("plan", go), ("summary", None)):
            p = patch.object(d, target, return_value=value)
            p.start()
            self.addCleanup(p.stop)
        p = patch.object(d, "wait", side_effect=lambda run, timeout: run)
        p.start()
        self.addCleanup(p.stop)

    def dispatch(self, results):
        def fake(workflow, inputs):
            self.calls.append((workflow, inputs))
            return results[workflow]
        return patch.object(d, "dispatch", side_effect=fake)

    def test_releases_and_publishes(self):
        runs = {"release.yml": done("Release"), "publish.yml": done("Publish release")}
        with self.dispatch(runs), patch.object(d, "release_pr", return_value=PR), \
             patch.object(d, "merge") as merge:
            d.run(prepare=False)
        merge.assert_called_once_with(PR)
        self.assertEqual(self.calls, [("release.yml", {"bump": "minor"}), ("publish.yml", {})])

    def test_prepare_stops_at_the_pull_request(self):
        with self.dispatch({"release.yml": done("Release")}), patch.object(d, "release_pr", return_value=PR), \
             patch.object(d, "merge") as merge:
            d.run(prepare=True)
        merge.assert_not_called()
        self.assertEqual([c[0] for c in self.calls], ["release.yml"])

    def test_failed_release_merges_nothing(self):
        with self.dispatch({"release.yml": done("Release", "failure")}), patch.object(d, "merge") as merge:
            with self.assertRaises(SystemExit):
                d.run(prepare=False)
        merge.assert_not_called()

    def test_blocked_day_fails_without_pressing_release(self):
        blocked = {"action": "blocked", "entries": [FIX], "reason": "the footage is old\n\nNo rendered.json yet"}
        with patch.object(d, "plan", return_value=blocked), self.dispatch({}):
            with self.assertRaises(SystemExit) as e:
                d.run(prepare=False)
        self.assertIn("No release today", str(e.exception))
        self.assertEqual(self.calls, [])

    def test_quiet_day_passes(self):
        with patch.object(d, "plan", return_value={"action": "skip", "reason": "nothing to release"}), \
             self.dispatch({}):
            d.run(prepare=False)
        self.assertEqual(self.calls, [])


if __name__ == "__main__":
    unittest.main()

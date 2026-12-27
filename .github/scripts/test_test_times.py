"""The times test_times.py reads out of CI's logs."""

import unittest

import test_times

LOG = """2026-12-25T19:58:31.1Z \u2500\u2500 3 files in 203 s, 3 at a time
2026-12-25T19:58:31.1Z   ok   172.5 s  unit.test.mjs
2026-12-25T19:58:31.1Z   ok     0.2 s  run.test.mjs
2026-12-25T19:58:31.1Z FAIL     9.0 s  boats.test.mjs
"""


class Times(unittest.TestCase):
    def test_only_files_that_passed_count(self):
        self.assertEqual(test_times.times_in(LOG), {"unit.test.mjs": 172.5, "run.test.mjs": 0.2})

    def test_the_median_is_taken_and_is_never_nothing(self):
        slower = LOG.replace("172.5", "300.0")
        slowest = LOG.replace("172.5", "900.0")
        self.assertEqual(test_times.medians([LOG, slowest, slower]), {"unit.test.mjs": 300, "run.test.mjs": 1})


if __name__ == "__main__":
    unittest.main()

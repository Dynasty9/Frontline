import unittest

from check_pr_title import problems


class PrTitleTest(unittest.TestCase):
    def test_good_titles_pass(self):
        for title in [
            "Show ping, warn of lag and say when the host stops responding",
            "Towers to climb and fight from",
            "Cleanup (simplify): tidy the shader texture budget counter",
            "Cleanup (shared helpers): one helper for building a kept triangle mesh",
            "Release v2.5.0: The AI commander bridges rivers in its way, and more besides, a long title",
            "Fix the OpenGL crash at battle start: draw on the main thread there",
            "Tidy the changelog for v2.2.1 to v2.5.0: one video per entry",
            "Lobby: Ready shows for everyone; Start gives players not ready a 25 s countdown",
        ]:
            self.assertEqual(problems(title), [], title)

    def test_bad_titles_fail(self):
        for title in [
            "",
            "some-branch/project-thread-abc123",
            "battle-feedback",
            "feat: add towers",
            "fix(net): ping",
            "[3/10] Blend rock detail across different scales",
            "WIP towers",
            "Type the wheel loop in Structure._batter_view",
            "FL_DEBUG_LOAD: time a player's own side of the load",
            "Keep idle-chat timing per battle so bridge_ai passes",
            "Share the fin lookup as VmPlane.fin_at",
            "Move vfx.gd's long shaders into shader files",
            "Use `Res.triangles` everywhere",
            "Fix main after #545",
            "make towers climbable",
            "Towers to climb and fight from.",
            "Recycle battle wrecks, break them up under fire, and bound guide wires and bodies too",
            "Cleanup (deslop): drop insignia_art's unused shape argument",
        ]:
            self.assertNotEqual(problems(title), [], title)


if __name__ == "__main__":
    unittest.main()

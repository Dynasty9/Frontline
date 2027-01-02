"""Changelog media survives validation, release filing, and publication."""

import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import changelog


class Videos(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        for name, value in {
            "LOG": root,
            "UNRELEASED": root / "unreleased",
            "WEB_JSON": root / "changelog.json",
            "CHANGELOG_MD": root / "CHANGELOG.md",
        }.items():
            p = patch.object(changelog, name, value)
            p.start()
            self.addCleanup(p.stop)
        self.folder = changelog.UNRELEASED / "fire"
        self.folder.mkdir(parents=True)
        (self.folder / "clip.webm").write_bytes(b"video fixture")
        (self.folder / "poster.jpg").write_bytes(b"poster fixture")
        self.entry = changelog.UNRELEASED / "fire.md"
        self.header = '+++\ntitle = "Fire"\nsummary = "Fire spreads."\nkind = "new"\n'
        self.media = '\n[[videos]]\nfile = "clip.webm"\nposter = "poster.jpg"\ncaption = "Flames spread."\n'
        self.write()

    def write(self, media=None):
        self.entry.write_text(self.header + (self.media if media is None else media) + '+++\nDetails.\n', encoding="utf-8")

    def test_release_preserves_media_and_writes_links(self):
        with patch.object(changelog, "pr_of", return_value=None):
            changelog.release("9.9.9")
        self.assertTrue((changelog.LOG / "v9.9.9/fire/clip.webm").is_file())
        data = json.loads(changelog.WEB_JSON.read_text(encoding="utf-8"))
        video = data["releases"][0]["entries"][0]["videos"][0]
        self.assertTrue(video["url"].endswith("/v9.9.9/fire/clip.webm"))
        self.assertTrue(video["poster"].endswith("/v9.9.9/fire/poster.jpg"))
        for text in [changelog.notes("9.9.9"), changelog.CHANGELOG_MD.read_text(encoding="utf-8")]:
            self.assertIn(f"[Watch: Flames spread.]({changelog.WEBSITE}/changelog/#v9.9.9)", text)
            self.assertIn("/v9.9.9/fire/clip.webm)", text)
            self.assertNotIn("/unreleased/", text)

    def test_a_new_entry_may_not_take_a_released_ones_name(self):
        self.assertEqual(changelog.check(None, False), 0)
        released = changelog.LOG / "v0.1.2"
        released.mkdir()
        (released / "release.toml").write_text('version = "0.1.2"\nname = "Fire"\ndate = "2026-01-01"\n', encoding="utf-8")
        (released / "fire.md").write_text(self.header + "+++\nDetails.\n", encoding="utf-8")
        with patch("sys.stderr") as err:
            self.assertEqual(changelog.check(None, False), 1)
        said = "".join(str(c.args[0]) for c in err.write.call_args_list if c.args)
        self.assertIn("already has that name", said)
        # two released entries of one name were let through before, and stay
        self.entry.unlink()
        again = changelog.LOG / "v0.1.3"
        again.mkdir()
        (again / "release.toml").write_text('version = "0.1.3"\nname = "Fire"\ndate = "2026-01-02"\n', encoding="utf-8")
        (again / "fire.md").write_text(self.header + "+++\nDetails.\n", encoding="utf-8")
        self.assertEqual(changelog.check(None, False), 0)

    def test_released_mp4_and_gif_clips_keep_their_direct_links(self):
        # clips filed before new ones had to be WebM still publish, each with a direct link to its file
        for minor, extension in enumerate(["mp4", "gif"]):
            folder = changelog.LOG / f"v9.8.{minor}" / "fire"
            folder.mkdir(parents=True)
            (folder / f"clip.{extension}").write_bytes(b"media fixture")
            (folder / "poster.jpg").write_bytes(b"poster fixture")
            (folder.parent / "fire.md").write_text(
                self.header + self.media.replace("clip.webm", f"clip.{extension}") + "+++\nDetails.\n", encoding="utf-8")
        with patch.dict("os.environ", {"CHANGELOG_IMAGE_REF": "review/media"}):
            changelog.build()
            publications = [changelog.notes("9.8.0"), changelog.notes("9.8.1"), changelog.CHANGELOG_MD.read_text(encoding="utf-8")]
        for minor, extension in enumerate(["mp4", "gif"]):
            expected = (f"[Direct {extension.upper()}](https://raw.githubusercontent.com/"
                        f"{changelog.REPO}/review/media/changelog/v9.8.{minor}/fire/clip.{extension})")
            self.assertIn(expected, publications[minor])
            self.assertIn(expected, publications[2])

    def test_release_notes_lead_with_installers_and_explain_updates(self):
        with patch.object(changelog, "pr_of", return_value=None):
            changelog.release("9.9.9")
        notes = changelog.notes("9.9.9").split("## Get it", 1)[1]
        self.assertIn("/v9.9.9/Frontline-windows-setup.exe)", notes)
        self.assertIn("/v9.9.9/Frontline-macos.dmg)", notes)
        self.assertIn("writable Applications folder", notes)
        self.assertIn("don't need to run the installer again", notes)
        self.assertIn("/v9.9.9/Frontline-linux.zip)", notes)

    def test_overview_precedes_expandable_detail_in_both_publications(self):
        with patch.object(changelog, "pr_of", return_value=None):
            changelog.release("9.9.9")
        for text in [changelog.notes("9.9.9"), changelog.CHANGELOG_MD.read_text()]:
            before, details = text.split("<details>", 1)
            self.assertIn("Fire spreads.", before)
            self.assertIn("[Watch: Flames spread.]", before)
            self.assertNotIn("Details.", before)
            self.assertIn("Details.", details)
            self.assertIn("</details>", details)

    def test_layout_comparisons_are_refused(self):
        (self.folder / "before.jpg").write_bytes(b"old layout")
        self.write(self.media + '\n[layout_comparison]\nbefore="before.jpg"\nafter="poster.jpg"\ncaption="Same viewport."\n')
        with self.assertRaises(changelog.EntryError):
            changelog.read_entry(self.entry)

    def test_before_and_after_pairs_follow_release_filing_and_publication(self):
        (self.folder / "before.jpg").write_bytes(b"the old look")
        self.write(self.media + '\n[[comparisons]]\nbefore = "before.jpg"\nafter = "poster.jpg"\ncaption = "Smoke now hangs low."\n')
        with patch.object(changelog, "pr_of", return_value=None):
            changelog.release("9.9.9")
        pair = json.loads(changelog.WEB_JSON.read_text())["releases"][0]["entries"][0]["comparisons"][0]
        self.assertTrue(pair["before"].endswith("/v9.9.9/fire/before.jpg"))
        self.assertTrue(pair["after"].endswith("/v9.9.9/fire/poster.jpg"))
        self.assertEqual(pair["caption"], "Smoke now hangs low.")
        for text in [changelog.notes("9.9.9"), changelog.CHANGELOG_MD.read_text()]:
            self.assertIn("| Before | After |", text)
            self.assertIn("![Before: Smoke now hangs low.]", text)
            self.assertIn("![After: Smoke now hangs low.]", text)

    def test_entries_without_pairs_publish_no_comparisons(self):
        with patch.object(changelog, "pr_of", return_value=None):
            changelog.release("9.9.9")
        self.assertNotIn("comparisons", json.loads(changelog.WEB_JSON.read_text())["releases"][0]["entries"][0])

    def test_rejects_missing_escaped_identical_or_uncaptioned_pairs(self):
        for before, after, caption in [("missing.jpg", "poster.jpg", "x"), ("../poster.jpg", "poster.jpg", "x"),
                                       ("poster.jpg", "poster.jpg", "x"), ("clip.webm", "poster.jpg", "x"),
                                       ("before.jpg", "poster.jpg", "")]:
            with self.subTest(before=before, caption=caption):
                (self.folder / "before.jpg").write_bytes(b"the old look")
                self.write(self.media + f'\n[[comparisons]]\nbefore = "{before}"\nafter = "{after}"\ncaption = "{caption}"\n')
                with self.assertRaises(changelog.EntryError):
                    changelog.read_entry(self.entry)

    def test_old_entries_need_no_video(self):
        self.write("")
        self.assertEqual(changelog.read_entry(self.entry)["videos"], [])

    def test_rejects_missing_unsupported_or_escaped_media_and_empty_caption(self):
        (self.folder / "clip.avi").write_bytes(b"avi")
        for old, new in [("clip.webm", "missing.webm"), ("clip.webm", "clip.avi"),
                         ("clip.webm", "../fire/clip.webm"), ("poster.jpg", "missing.jpg"),
                         ("Flames spread.", "")]:
            with self.subTest(new=new):
                self.write(self.media.replace(old, new))
                with self.assertRaises(changelog.EntryError):
                    changelog.read_entry(self.entry)

    def test_new_clips_are_webm(self):
        for extension in ["mp4", "gif"]:
            with self.subTest(extension=extension):
                name = f"clip.{extension}"
                (self.folder / name).write_bytes(b"media fixture")
                self.write(self.media.replace("clip.webm", name))
                with self.assertRaises(changelog.EntryError):
                    changelog.read_entry(self.entry)
        self.write()
        self.assertEqual(changelog.read_entry(self.entry)["videos"][0]["file"], "clip.webm")

    def test_released_entries_keep_their_mp4_and_gif_clips(self):
        folder = changelog.LOG / "v9.8.0" / "fire"
        folder.mkdir(parents=True)
        (folder / "poster.jpg").write_bytes(b"poster fixture")
        for extension in ["mp4", "gif"]:
            with self.subTest(extension=extension):
                (folder / f"clip.{extension}").write_bytes(b"media fixture")
                entry = folder.parent / "fire.md"
                entry.write_text(self.header + self.media.replace("clip.webm", f"clip.{extension}") + "+++\n", encoding="utf-8")
                self.assertEqual(changelog.read_entry(entry)["videos"][0]["file"], f"clip.{extension}")

    def test_a_change_leads_with_one_clip_or_before_and_after(self):
        for name in ["a.jpg", "b.jpg", "c.jpg", "d.jpg", "e.jpg", "f.jpg", "clip2.webm"]:
            (self.folder / name).write_bytes(b"fixture")
        pair = '\n[[comparisons]]\nbefore = "{}"\nafter = "{}"\ncaption = "What changed."\n'
        shot = '\n[[screenshots]]\nfile = "{}"\ncaption = "A picture."\n'
        refused = {
            "two clips": self.media + self.media.replace("clip.webm", "clip2.webm"),
            "three before and afters": pair.format("a.jpg", "b.jpg") + pair.format("c.jpg", "d.jpg") + pair.format("e.jpg", "f.jpg"),
            "two pictures": shot.format("a.jpg") + shot.format("b.jpg"),
            "a picture beside a clip": self.media + shot.format("a.jpg"),
            "a picture beside a before and after": pair.format("a.jpg", "b.jpg") + shot.format("c.jpg"),
        }
        for case, media in refused.items():
            with self.subTest(case=case):
                self.write(media)
                with self.assertRaises(changelog.EntryError):
                    changelog.read_entry(self.entry)
        allowed = {
            "a clip": self.media,
            "a clip and a before and after": self.media + pair.format("a.jpg", "b.jpg"),
            "two before and afters": pair.format("a.jpg", "b.jpg") + pair.format("c.jpg", "d.jpg"),
            "one picture": shot.format("a.jpg"),
            "nothing": "",
        }
        for case, media in allowed.items():
            with self.subTest(case=case):
                self.write(media)
                changelog.read_entry(self.entry)

    def test_rejects_oversized_clip(self):
        with patch.object(changelog, "MAX_VIDEO", 1):
            with self.assertRaises(changelog.EntryError):
                changelog.read_entry(self.entry)

    def test_rejects_malformed_video_tables(self):
        for media in ['videos = "clip.webm"\n', 'videos = ["clip.webm"]\n']:
            with self.subTest(media=media):
                self.write(media)
                with self.assertRaises(changelog.EntryError):
                    changelog.read_entry(self.entry)


if __name__ == "__main__":
    unittest.main()

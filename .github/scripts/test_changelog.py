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
        (self.folder / "clip.mp4").write_bytes(b"video fixture")
        (self.folder / "poster.jpg").write_bytes(b"poster fixture")
        self.entry = changelog.UNRELEASED / "fire.md"
        self.header = '+++\ntitle = "Fire"\nsummary = "Fire spreads."\nkind = "new"\n'
        self.media = '\n[[videos]]\nfile = "clip.mp4"\nposter = "poster.jpg"\ncaption = "Flames spread."\n'
        self.write()

    def write(self, media=None):
        self.entry.write_text(self.header + (self.media if media is None else media) + '+++\nDetails.\n', encoding="utf-8")

    def test_release_preserves_media_and_writes_links(self):
        with patch.object(changelog, "pr_of", return_value=None):
            changelog.release("9.9.9")
        self.assertTrue((changelog.LOG / "v9.9.9/fire/clip.mp4").is_file())
        data = json.loads(changelog.WEB_JSON.read_text(encoding="utf-8"))
        video = data["releases"][0]["entries"][0]["videos"][0]
        self.assertTrue(video["url"].endswith("/v9.9.9/fire/clip.mp4"))
        self.assertTrue(video["poster"].endswith("/v9.9.9/fire/poster.jpg"))
        for text in [changelog.notes("9.9.9"), changelog.CHANGELOG_MD.read_text(encoding="utf-8")]:
            self.assertIn(f"[Watch: Flames spread.]({changelog.WEBSITE}/changelog/#v9.9.9)", text)

    def test_all_clip_formats_have_direct_links_after_release_filing(self):
        media = ""
        for extension in ["webm", "mp4", "gif"]:
            name = f"clip.{extension}"
            (self.folder / name).write_bytes(b"media fixture")
            media += self.media.replace("clip.mp4", name)
        self.write(media)
        with patch.object(changelog, "pr_of", return_value=None), patch.dict(
            "os.environ", {"CHANGELOG_IMAGE_REF": "review/media"}
        ):
            changelog.release("9.9.9")
            publications = [changelog.notes("9.9.9"), changelog.CHANGELOG_MD.read_text(encoding="utf-8")]
        for text in publications:
            before, details = text.split("<details>", 1)
            for extension in ["webm", "mp4", "gif"]:
                expected = (f"[Direct {extension.upper()}](https://raw.githubusercontent.com/"
                            f"{changelog.REPO}/review/media/changelog/v9.9.9/fire/clip.{extension})")
                self.assertIn(expected, before if extension == "webm" else details)
            self.assertIn(f"[Watch: Flames spread.]({changelog.WEBSITE}/changelog/#v9.9.9)", before)
            self.assertNotIn("/unreleased/", text)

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
        self.write(self.media + '\n[[screenshots]]\nfile = "poster.jpg"\ncaption = "Source still."\n')
        with patch.object(changelog, "pr_of", return_value=None):
            changelog.release("9.9.9")
        for text in [changelog.notes("9.9.9"), changelog.CHANGELOG_MD.read_text()]:
            before, details = text.split("<details>", 1)
            self.assertIn("Fire spreads.", before)
            self.assertIn("[Watch: Flames spread.]", before)
            self.assertNotIn("Source still.", before)
            self.assertIn("Source still.", details)
            self.assertIn("Details.", details)
            self.assertIn("</details>", details)

    def test_layout_comparison_follows_release_filing_and_publication(self):
        (self.folder / "before.jpg").write_bytes(b"old layout")
        self.write(self.media + '\n[layout_comparison]\nbefore="before.jpg"\nafter="poster.jpg"\ncaption="Same viewport, different layouts."\n')
        with patch.object(changelog, "pr_of", return_value=None):
            changelog.release("9.9.9")
        layout = json.loads(changelog.WEB_JSON.read_text())["releases"][0]["entries"][0]["layoutComparison"]
        self.assertTrue(layout["before"].endswith("/v9.9.9/fire/before.jpg"))
        self.assertTrue(layout["after"].endswith("/v9.9.9/fire/poster.jpg"))
        for text in [changelog.notes("9.9.9"), changelog.CHANGELOG_MD.read_text()]:
            self.assertIn("Compare changelog layouts", text)
            self.assertIn("Same viewport, different layouts.", text)
            self.assertIn("Before: old changelog layout", text)
            self.assertIn("After: new changelog layout", text)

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
                                       ("poster.jpg", "poster.jpg", "x"), ("clip.mp4", "poster.jpg", "x"),
                                       ("before.jpg", "poster.jpg", "")]:
            with self.subTest(before=before, caption=caption):
                (self.folder / "before.jpg").write_bytes(b"the old look")
                self.write(self.media + f'\n[[comparisons]]\nbefore = "{before}"\nafter = "{after}"\ncaption = "{caption}"\n')
                with self.assertRaises(changelog.EntryError):
                    changelog.read_entry(self.entry)

    def test_rejects_missing_escaped_or_identical_layout_images(self):
        for before, after in [("missing.jpg", "poster.jpg"), ("../poster.jpg", "poster.jpg"), ("poster.jpg", "poster.jpg")]:
            with self.subTest(before=before):
                self.write(self.media + f'\n[layout_comparison]\nbefore="{before}"\nafter="{after}"\ncaption="Layout comparison."\n')
                with self.assertRaises(changelog.EntryError):
                    changelog.read_entry(self.entry)

    def test_old_entries_need_no_video(self):
        self.write("")
        self.assertEqual(changelog.read_entry(self.entry)["videos"], [])

    def test_rejects_missing_unsupported_or_escaped_media_and_empty_caption(self):
        (self.folder / "clip.avi").write_bytes(b"avi")
        for old, new in [("clip.mp4", "missing.mp4"), ("clip.mp4", "clip.avi"),
                         ("clip.mp4", "../fire/clip.mp4"), ("poster.jpg", "missing.jpg"),
                         ("Flames spread.", "")]:
            with self.subTest(new=new):
                self.write(self.media.replace(old, new))
                with self.assertRaises(changelog.EntryError):
                    changelog.read_entry(self.entry)

    def test_accepts_webm_and_gif(self):
        for extension in ["webm", "gif"]:
            with self.subTest(extension=extension):
                name = f"clip.{extension}"
                (self.folder / name).write_bytes(b"media fixture")
                self.write(self.media.replace("clip.mp4", name))
                self.assertEqual(changelog.read_entry(self.entry)["videos"][0]["file"], name)

    def test_rejects_oversized_clip(self):
        with patch.object(changelog, "MAX_VIDEO", 1):
            with self.assertRaises(changelog.EntryError):
                changelog.read_entry(self.entry)

    def test_rejects_malformed_video_tables(self):
        for media in ['videos = "clip.mp4"\n', 'videos = ["clip.mp4"]\n']:
            with self.subTest(media=media):
                self.write(media)
                with self.assertRaises(changelog.EntryError):
                    changelog.read_entry(self.entry)


if __name__ == "__main__":
    unittest.main()

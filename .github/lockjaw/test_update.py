import hashlib
import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import update


def release(tag, *, draft=False, preview=False):
    return {"draft": draft, "prerelease": preview, "tag_name": tag}


class TestFormula(unittest.TestCase):
    def setUp(self):
        self.original = update.FORMULA.read_text()
        self.hashes = {k: str(i) * 64 for i, k in enumerate(update.ARCHIVES, 1)}

    def test_selects_newest_stable_once(self):
        self.assertIsNone(update.next_tag([], self.original))
        tags = [release("v1.9.9"), release("v1.10.0"), release("v2.0.0", draft=True),
                release("v3.0.0-beta", preview=True)]
        current = update.render(self.original, "v1.9.8", self.hashes)
        self.assertEqual(update.next_tag(tags, current), "v1.10.0")
        for tag in ("v1.10.0", "v2.0.0"):
            self.assertIsNone(update.next_tag(tags, update.render(current, tag, self.hashes)))
        with self.assertRaises(ValueError):
            update.next_tag([release("v1.0.0\nother=bad")], current)

    def test_platform_mapping_and_test_survive_repeated_updates(self):
        result = update.render(self.original, "v1.0.0", self.hashes)
        self.assertEqual(result, update.render(result, "v1.0.0", self.hashes))
        self.assertEqual(result.split("  test do")[1], self.original.split("  test do")[1])
        for key, asset in update.ARCHIVES.items():
            self.assertIn(f'/v1.0.0/{asset}"\n      sha256 "{self.hashes[key]}"', result)
        self.assertNotIn("depends_on", result)
        self.hashes.popitem()
        with self.assertRaises(ValueError):
            update.render(self.original, "v1.0.0", self.hashes)

    @patch("update.api", return_value={"sha": "a" * 40})
    @patch("update.subprocess.run")
    def test_each_digest_requires_a_verified_archive(self, run, _api):
        with tempfile.TemporaryDirectory() as work:
            for name in update.ARCHIVES.values():
                (Path(work) / name).write_bytes(name.encode())
            subjects = [{"name": n, "digest": {"sha256": hashlib.sha256(n.encode()).hexdigest()}}
                        for n in update.ARCHIVES.values()]

            def evidence():
                return json.dumps([{"verificationResult": {"statement": {"subject": subjects}}}])

            run.return_value.stdout = evidence()
            self.assertEqual(len(update.verify("v1.2.3", Path(work))), 4)
            calls = run.call_args_list[1:]
            self.assertEqual(len(calls), 4)
            for call in calls:
                args = call.args[0]
                self.assertIn("refs/tags/v1.2.3", args)
                self.assertIn(update.WORKFLOW, args)
                self.assertIn("a" * 40, args)
                self.assertTrue(call.kwargs["check"])
            subjects[0]["name"], subjects[1]["name"] = subjects[1]["name"], subjects[0]["name"]
            run.return_value.stdout = evidence()
            with self.assertRaisesRegex(ValueError, "No verified subject"):
                update.verify("v1.2.3", Path(work))
            run.side_effect = [None, subprocess.CalledProcessError(1, ["gh"])]
            with self.assertRaises(subprocess.CalledProcessError):
                update.verify("v1.2.3", Path(work))

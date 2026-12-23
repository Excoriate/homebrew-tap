import unittest
from unittest.mock import patch

import promote


class TestPromotion(unittest.TestCase):
    def test_only_newer_latest_stable(self):
        release = {"draft": False, "prerelease": False, "tag_name": "v0.10.0"}
        promote.check_release("v0.10.0", "0.9.9", release)
        for tag, current, changes in [
            ("v0.10.0", "0.10.0", {}),
            ("v0.10.0", "0.11.0", {}),
            ("v0.10.0", "0.1.0", {"draft": True}),
            ("v0.10.0", "0.1.0", {"prerelease": True}),
            ("v0.9.2", "0.1.0", {}),
            ("v0.10.0-rc.1", "0.1.0", {"tag_name": "v0.10.0-rc.1"}),
        ]:
            with self.subTest(tag=tag, changes=changes), self.assertRaises(ValueError):
                promote.check_release(tag, current, release | changes)

    def test_consumer_job_must_actually_run_on_tagged_source(self):
        sha = "a" * 40
        run = {"head_sha": sha, "head_branch": "main", "event": "workflow_run", "id": 7}
        step = {"name": f"Test v0.1.0 at {sha}", "conclusion": "success"}
        job = {"name": "Verify published Go module and CLI v0.1.0", "conclusion": "success", "steps": [step]}
        ci = {"id": 5, "head_sha": sha, "conclusion": "success"}
        gate = {"name": "CI required", "conclusion": "success"}

        def response(status="identical", build=run, check=job, push=ci, required=gate):
            return [{"sha": sha}, {"status": status}, {"workflow_runs": [push]}, {"jobs": [required]},
                    {"workflow_runs": [build]}, {"jobs": [check]}]

        retry = run | {"event": "workflow_dispatch", "head_sha": "b" * 40}
        for build in [run, retry]:
            with patch("promote.api", side_effect=response(build=build)):
                self.assertEqual(promote.verified_source("v0.1.0"), sha)
        for result in [
            response(status="diverged"), response(push=ci | {"head_sha": "b" * 40}),
            response(required=gate | {"conclusion": "failure"}),
            response(build=retry, check=job | {"steps": [step | {"name": "Test v0.1.0 at " + "b" * 40}]}),
            response(check=job | {"steps": [step | {"conclusion": "skipped"}]}),
            response(check=job | {"conclusion": "skipped"}), response(check=job | {"name": "other"}),
        ]:
            with patch("promote.api", side_effect=result), self.assertRaises(ValueError):
                promote.verified_source("v0.1.0")

    def test_preserve_formula_behavior(self):
        original = promote.FORMULA.read_text()
        updated = promote.render(original, "v1.2.3", "https://example.org/source", "c" * 64)
        self.assertIn('  version "1.2.3"', updated)
        self.assertIn('  url "https://example.org/source"', updated)
        self.assertIn('  sha256 "' + "c" * 64 + '"', updated)
        self.assertEqual(original.split("  license")[1], updated.split("  license")[1])

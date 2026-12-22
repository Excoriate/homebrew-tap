"""Prepare the existing source formula for a verified stable TFTest release."""
import hashlib
import json
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

REPO = "Excoriate/tftest"
FORMULA = Path("Formula/tftest.rb")


def api(path):
    return json.loads(subprocess.check_output(["gh", "api", f"repos/{REPO}/{path}"]))


def version(tag):
    if not re.fullmatch(r"v(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)", tag, re.ASCII):
        raise ValueError("Expected vMAJOR.MINOR.PATCH")
    return tuple(map(int, tag[1:].split(".")))


def check_release(tag, current, release):
    if release["draft"] or release["prerelease"] or release["tag_name"] != tag:
        raise ValueError("Choose the latest published stable release")
    if version(tag) <= version("v" + current.split("-")[0]):
        raise ValueError("Not a newer release")


def verified_source(tag):
    sha = api(f"commits/{tag}")["sha"]
    if not re.fullmatch("[a-f0-9]{40}", sha):
        raise ValueError("Invalid source revision")
    if api(f"compare/{sha}...main")["status"] not in ("identical", "ahead"):
        raise ValueError("Tag is not on main")
    runs = api(f"actions/workflows/release.yaml/runs?head_sha={sha}&status=success")["workflow_runs"]
    for run in runs:
        if run["head_sha"] != sha or run["head_branch"] != "main" or run["event"] not in ("workflow_run", "workflow_dispatch"):
            continue
        jobs = api(f"actions/runs/{run['id']}/jobs")["jobs"]
        if any(job["name"] == f"Verify published Go module and CLI {tag}"
               and job["conclusion"] == "success" for job in jobs):
            return sha
    raise ValueError("No successful TFTest release consumer check for this commit")


def render(original, tag, url, digest):
    lines = original.splitlines(keepends=True)
    for field, value in (("url", url), ("version", tag[1:]), ("sha256", digest)):
        index, = [i for i, line in enumerate(lines) if line.startswith(f"  {field} ")]
        lines[index] = f'  {field} "{value}"\n'
    return "".join(lines)


def main(tag):
    version(tag)
    original = FORMULA.read_text()
    current, = re.findall(r'^  version "([^"]+)"$', original, re.M)
    check_release(tag, current, api("releases/latest"))
    sha = verified_source(tag)
    url = f"https://github.com/{REPO}/archive/{sha}.tar.gz"
    with urllib.request.urlopen(url, timeout=60) as response:
        digest = hashlib.sha256(response.read()).hexdigest()
    FORMULA.write_text(render(original, tag, url, digest))
    print(f"TFTest {tag} from {sha}, sha256={digest}")


if __name__ == "__main__":
    main(sys.argv[1])

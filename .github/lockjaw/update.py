"""Promote verified Lockjaw releases without a cross-repository write token."""
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

REPO = "Excoriate/lockjaw"
WORKFLOW = f"{REPO}/.github/workflows/release.yml"
FORMULA = Path("Formula/lockjaw.rb")
ARCHIVES = {
    (platform, cpu): f"lockjaw_{platform}_{cpu}.tar.gz"
    for platform in ("darwin", "linux")
    for cpu in ("amd64", "arm64")
}


def api(endpoint):
    return json.loads(subprocess.check_output(["gh", "api", f"repos/{REPO}/{endpoint}"]))


def version(text):
    if not re.fullmatch(r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)", text):
        raise ValueError(f"Expected a stable version, got {text!r}")
    return tuple(map(int, text.split(".")))


def next_tag(releases, formula):
    tags = [r["tag_name"] for r in releases if not r["draft"] and not r["prerelease"]]
    if not tags:
        return None
    if any(not t.startswith("v") for t in tags):
        raise ValueError("Expected v-prefixed release tags")
    candidate = max(version(t[1:]) for t in tags)
    current, = re.findall(r'^  version "([^"]+)"$', formula, re.M)
    installed = version(current.split("-")[0])
    if candidate < installed or (candidate == installed and "-" not in current):
        return None
    return "v" + ".".join(map(str, candidate))


def verify(tag, directory):
    sha = api(f"commits/{tag}")["sha"]
    if not re.fullmatch("[a-f0-9]{40}", sha):
        raise ValueError("Invalid source revision")
    bundle = directory / "provenance.sigstore.json"
    files = [bundle.name, *ARCHIVES.values()]
    subprocess.run(["gh", "release", "download", tag, "-R", REPO, "--dir", str(directory),
                    *[arg for name in files for arg in ("--pattern", name)]], check=True)
    hashes = {}
    for key, name in ARCHIVES.items():
        artifact = directory / name
        result = subprocess.run(["gh", "attestation", "verify", str(artifact), "--repo", REPO,
                                 "--bundle", str(bundle), "--signer-workflow", WORKFLOW,
                                 "--source-ref", "refs/tags/" + tag, "--source-digest", sha,
                                 "--deny-self-hosted-runners", "--format", "json"],
                                check=True, stdout=subprocess.PIPE)
        digest = hashlib.sha256(artifact.read_bytes()).hexdigest()
        subjects = [item for attestation in json.loads(result.stdout)
                    for item in attestation["verificationResult"]["statement"]["subject"]]
        if not any(item["name"] == name and item["digest"]["sha256"] == digest for item in subjects):
            raise ValueError(f"No verified subject for {name}")
        hashes[key] = digest
    return hashes


def render(original, tag, hashes):
    version(tag.removeprefix("v"))
    if not tag.startswith("v") or set(hashes) != set(ARCHIVES):
        raise ValueError("Missing supported release target")
    lines = original.splitlines()
    test = lines[lines.index("  test do"):]
    lines = lines[:3] + [f'  version "{tag[1:]}"', '  license "MIT"']
    for platform, os_name in [("darwin", "macos"), ("linux", "linux")]:
        lines += ["", f"  on_{os_name} do"]
        for cpu, machine in [("arm64", "arm"), ("amd64", "intel")]:
            key = platform, cpu
            digest = hashes[key]
            if not re.fullmatch("[a-f0-9]{64}", digest):
                raise ValueError("Invalid archive digest")
            if machine == "intel":
                lines.append("")
            lines += [f"    on_{machine} do",
                      f'      url "https://github.com/{REPO}/releases/download/{tag}/{ARCHIVES[key]}"',
                      f'      sha256 "{digest}"', "    end"]
        lines.append("  end")
    return "\n".join(lines + ["", "  def install", '    bin.install "lockjaw"', "  end", "", *test, ""])


def main():
    original = FORMULA.read_text()
    tag = next_tag(api("releases?per_page=100"), original)
    if not tag:
        print("No newer stable Lockjaw release.")
        return
    with tempfile.TemporaryDirectory() as work:
        result = render(original, tag, verify(tag, Path(work)))
    payload = base64.b64encode(result.encode()).decode()
    with open(os.environ["GITHUB_OUTPUT"], "a") as out:
        print(f"tag={tag}\nformula={payload}", file=out)


if __name__ == "__main__":
    main()

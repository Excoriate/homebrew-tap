class Lockjaw < Formula
  desc "Audit Terraform version pins, provider locks and CI workflows"
  homepage "https://github.com/Excoriate/lockjaw"
  url "https://github.com/Excoriate/lockjaw/archive/00b50700caf1806692b62115a891425b64a0858b.tar.gz"
  version "0.0.0-20261213175512-00b50700caf1"
  sha256 "7c1a45be7eb2f16aa9c6ff383050d6bc004ec66479522e8ca6cdc8e44e4cedb2"
  license "MIT"

  depends_on "go" => :build

  def install
    ldflags = %W[
      -s -w
      -X github.com/Excoriate/lockjaw/internal/cli.Version=v#{version}
      -X github.com/Excoriate/lockjaw/internal/cli.Commit=00b50700caf1806692b62115a891425b64a0858b
      -X github.com/Excoriate/lockjaw/internal/cli.Date=2026-12-13T17:55:12Z
    ]
    system "go", "build", *std_go_args(ldflags:), "-mod=readonly", "./cmd/lockjaw"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/lockjaw version")
    skills = JSON.parse(shell_output("#{bin}/lockjaw skills list --format json"))
    assert_includes skills, "lockjaw-audit"
    assert_includes skills, "lockjaw-triage"
    (testpath/".terraform-version").write "latest\n"
    report = JSON.parse(shell_output("#{bin}/lockjaw scan . --no-cache -f json", 1))
    assert report.fetch("summary").fetch("coverage_complete")
    assert_includes report.fetch("findings").map { |finding| finding.fetch("rule") }, "LJ-CORE-003"
  end
end

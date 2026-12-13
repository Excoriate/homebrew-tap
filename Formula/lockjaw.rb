class Lockjaw < Formula
  desc "Audit Terraform version pins, provider locks and CI workflows"
  homepage "https://github.com/Excoriate/lockjaw"
  url "https://github.com/Excoriate/lockjaw/archive/eb7feff9f8e6417c3a92ee4caa8848565ea00594.tar.gz"
  version "0.0.0-20261213210325-eb7feff9f8e6"
  sha256 "818bc576c5f1ac9789cc08c7aef873ef32f540633e1b85e6f7530bfdada4b440"
  license "MIT"

  depends_on "go" => :build

  def install
    ldflags = %W[
      -s -w
      -X github.com/Excoriate/lockjaw/internal/cli.Version=v#{version}
      -X github.com/Excoriate/lockjaw/internal/cli.Commit=eb7feff9f8e6417c3a92ee4caa8848565ea00594
      -X github.com/Excoriate/lockjaw/internal/cli.Date=2026-12-13T21:03:25Z
    ]
    system "go", "build", *std_go_args(ldflags:), "-mod=readonly", "./cmd/lockjaw"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/lockjaw version")
    skills = JSON.parse(shell_output("#{bin}/lockjaw skills list --format json"))
    assert_includes skills, "lockjaw-audit"
    assert_includes skills, "lockjaw-triage"
    (testpath/".github/workflows").mkpath
    (testpath/".github/workflows/test.yml").write <<~YAML
      jobs:
        test:
          steps:
            - uses: team/example@0123456789abcdef0123456789abcdef01234567
    YAML
    clean = JSON.parse(shell_output("#{bin}/lockjaw scan . --require-inputs --no-cache -f json"))
    assert_equal ["pin-only"], clean.fetch("dependencies").map { |dependency| dependency.fetch("status") }
    assert_empty clean.fetch("findings")
    (testpath/".terraform-version").write "latest\n"
    report = JSON.parse(shell_output("#{bin}/lockjaw scan . --no-cache -f json", 1))
    assert report.fetch("summary").fetch("coverage_complete")
    assert_includes report.fetch("findings").map { |finding| finding.fetch("rule") }, "LJ-CORE-003"
  end
end

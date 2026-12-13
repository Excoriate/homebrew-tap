class Lockjaw < Formula
  desc "Audit Terraform version pins, provider locks and CI workflows"
  homepage "https://github.com/Excoriate/lockjaw"
  url "https://github.com/Excoriate/lockjaw/archive/178f4780eb5f21a4b1b968328f73e163873f9924.tar.gz"
  version "0.0.0-20261213191138-178f4780eb5f"
  sha256 "d06530623b0dc24c13447505c327a8a6b6482ca14e90517ee3eaa4ff728d91c7"
  license "MIT"

  depends_on "go" => :build

  def install
    ldflags = %W[
      -s -w
      -X github.com/Excoriate/lockjaw/internal/cli.Version=v#{version}
      -X github.com/Excoriate/lockjaw/internal/cli.Commit=178f4780eb5f21a4b1b968328f73e163873f9924
      -X github.com/Excoriate/lockjaw/internal/cli.Date=2026-12-13T19:11:38Z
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

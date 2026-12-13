class Lockjaw < Formula
  desc "Audit Terraform version pins, provider locks and CI workflows"
  homepage "https://github.com/Excoriate/lockjaw"
  url "https://github.com/Excoriate/lockjaw/archive/6ede073e5965ab286dd45c9518ba01aa6bbc51ee.tar.gz"
  version "0.0.0-20261213181715-6ede073e5965"
  sha256 "8263ea730230bb4650cf6827c2bcfdaada81ad86ce0e89e8a274d60cde5bec42"
  license "MIT"

  depends_on "go" => :build

  def install
    ldflags = %W[
      -s -w
      -X github.com/Excoriate/lockjaw/internal/cli.Version=v#{version}
      -X github.com/Excoriate/lockjaw/internal/cli.Commit=6ede073e5965ab286dd45c9518ba01aa6bbc51ee
      -X github.com/Excoriate/lockjaw/internal/cli.Date=2026-12-13T18:17:15Z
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

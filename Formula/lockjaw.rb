class Lockjaw < Formula
  desc "Audit Terraform version pins, provider locks and CI workflows"
  homepage "https://github.com/Excoriate/lockjaw"
  url "https://github.com/Excoriate/lockjaw/archive/2563f1db7c7015106e121215d483b546935fecc4.tar.gz"
  version "0.0.0-20261213165450-2563f1db7c70"
  sha256 "438f5d3fbea8f8e2ad6b9f7bdf334a048a7ba3f9b7b9d91592e189df28677e19"
  license "MIT"

  depends_on "go" => :build

  def install
    ldflags = "-s -w -X github.com/Excoriate/lockjaw/internal/cli.Version=v#{version}"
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

class Lockjaw < Formula
  desc "Audit Terraform version pins, provider locks and CI workflows"
  homepage "https://github.com/Excoriate/lockjaw"
  url "https://github.com/Excoriate/lockjaw/archive/d5707e77acb31a573d94208a12ee49d7ad66e42f.tar.gz"
  version "0.0.0-20261213155921-d5707e77acb3"
  sha256 "b8dd92098c909d4e19e549d78a1f2ce3529517d28bc880e2cfedd46a8306fc42"
  license "MIT"

  depends_on "go" => :build

  def install
    ldflags = "-s -w -X github.com/Excoriate/lockjaw/internal/cli.Version=v#{version}"
    system "go", "build", *std_go_args(ldflags:), "-mod=readonly", "./cmd/lockjaw"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/lockjaw version")
    (testpath/".terraform-version").write "latest\n"
    report = JSON.parse(shell_output("#{bin}/lockjaw scan . --no-cache -f json", 1))
    assert report.fetch("summary").fetch("coverage_complete")
    assert_includes report.fetch("findings").map { |finding| finding.fetch("rule") }, "LJ-CORE-003"
  end
end

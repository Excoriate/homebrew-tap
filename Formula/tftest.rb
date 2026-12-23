class Tftest < Formula
  desc "Test Terraform input contracts offline and run explicit plan tests"
  homepage "https://github.com/Excoriate/tftest"
  url "https://github.com/Excoriate/tftest/archive/9d19d38f9dc095770ca7960cbaef9f22ee0254ef.tar.gz"
  version "0.1.0"
  sha256 "2a31b4cd46535b7b5875939792fd7b2cc7bbb51cd863b62f9f5a4702ea5aeb15"
  license "Apache-2.0"

  depends_on "go" => :build

  def install
    ENV["GOWORK"] = "off"
    ldflags = "-s -w -X github.com/Excoriate/tftest/internal/cli.Version=v#{version}"
    system "go", "build", *std_go_args(ldflags:), "-mod=readonly", "./cmd/tftest"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/tftest version")
    (testpath/"variables.tf").write <<~HCL
      variable "name" {
        type = string
        validation {
          condition     = can(regex("^[a-z]+$", var.name))
          error_message = "Use lowercase letters."
        }
      }
    HCL
    (testpath/"tftest.yaml").write <<~YAML
      variables:
        name:
          accept: [dev]
          reject: [DEV]
    YAML
    report = JSON.parse(shell_output("#{bin}/tftest test inputs --format json"))
    assert_equal 2, report.fetch("counts").fetch("pass")
    (testpath/"variables.tf").atomic_write (testpath/"variables.tf").read.sub("^[a-z]+$", "[")
    broken = JSON.parse(shell_output("#{bin}/tftest lint --format json", 1))
    assert_equal "pattern", broken.fetch("results").first.fetch("code")
    assert_equal 1, broken.fetch("counts").fetch("error")
  end
end

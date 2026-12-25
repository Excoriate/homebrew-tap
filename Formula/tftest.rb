class Tftest < Formula
  desc "Test Terraform input contracts offline and run explicit plan tests"
  homepage "https://github.com/Excoriate/tftest"
  url "https://github.com/Excoriate/tftest/archive/91afa425a171afa058fb554156cb7024c16b66ac.tar.gz"
  version "0.1.2"
  sha256 "2ab4faf86907ecf8f0447559ea52f7da565da39e99b0e8fdbe9457092af8f73e"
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

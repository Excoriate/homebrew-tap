class Tftest < Formula
  desc "Test Terraform input contracts offline and run explicit plan tests"
  homepage "https://github.com/Excoriate/tftest"
  url "https://github.com/Excoriate/tftest/archive/c184423167e2cf4ba31aac3ed48ef37b8997a1d4.tar.gz"
  version "0.0.0-20261222131124-c184423167e2"
  sha256 "80f3135c6bc938c7b4be3942777c4bd89262164fc3aff71e306a347c60835fae"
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

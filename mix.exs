defmodule VoltBugs.MixProject do
  use Mix.Project

  def project do
    [
      app: :volt_bugs,
      version: "0.1.0",
      elixir: "~> 1.17",
      deps: deps()
    ]
  end

  def application do
    [extra_applications: [:logger]]
  end

  # Pinned exactly so the reproductions are deterministic. 0.14.12 is the
  # latest release at time of writing.
  defp deps do
    [
      {:volt, "== 0.14.12"},
      # Only for dev_server_check.exs — stand up the dev server over real HTTP.
      {:bandit, "~> 1.11"},
      {:req, "~> 0.5"}
    ]
  end
end

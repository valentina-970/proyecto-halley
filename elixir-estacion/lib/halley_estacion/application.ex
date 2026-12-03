defmodule HalleyEstacion.Application do
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      Halley.Cola,
      Halley.Procesador,
      {Bandit, plug: Halley.Router, port: 8083}
    ]

    opts = [
      strategy: :one_for_one,
      name: HalleyEstacion.Supervisor
    ]

    Supervisor.start_link(children, opts)
  end
end

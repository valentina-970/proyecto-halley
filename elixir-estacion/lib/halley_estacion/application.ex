defmodule HalleyEstacion.Application do
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      Halley.Pid,
      Halley.Cola,
      Halley.Version,
      {Registry, keys: :unique, name: Halley.EnCurso},
      {DynamicSupervisor, strategy: :one_for_one, name: Halley.ConsultasSup},
      {Task.Supervisor, name: Halley.Tareas},
      Halley.Suscripciones,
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

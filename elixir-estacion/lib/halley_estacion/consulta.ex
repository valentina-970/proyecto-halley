defmodule Halley.Consulta do
  use GenServer, restart: :temporary

  def start_link({clave, trabajo}) do
    GenServer.start_link(
      __MODULE__,
      trabajo,
      name: {:via, Registry, {Halley.EnCurso, clave}}
    )
  end

  def child_spec({clave, trabajo}) do
    %{
      id: {__MODULE__, clave},
      start: {__MODULE__, :start_link, [{clave, trabajo}]},
      restart: :temporary
    }
  end

  @impl true
  def init(trabajo) do
    {:ok, %{trabajo: trabajo, tarea: nil, esperando: []}}
  end

  @impl true
  def handle_call(:respuesta, desde, %{tarea: nil} = estado) do
    tarea = Task.Supervisor.async_nolink(Halley.Tareas, estado.trabajo)
    {:noreply, %{estado | tarea: tarea, esperando: [desde]}}
  end

  def handle_call(:respuesta, desde, estado) do
    {:noreply, %{estado | esperando: [desde | estado.esperando]}}
  end

  @impl true
  def handle_info({ref, resultado}, %{tarea: %{ref: ref}} = estado) do
    Process.demonitor(ref, [:flush])
    responder(estado.esperando, resultado)
    {:stop, :normal, %{estado | tarea: nil, esperando: []}}
  end

  def handle_info({:DOWN, ref, :process, _pid, _razon}, %{tarea: %{ref: ref}} = estado) do
    responder(estado.esperando, {:error, {:servicio, "razonador"}})
    {:stop, :normal, %{estado | tarea: nil, esperando: []}}
  end

  defp responder(esperando, resultado) do
    Enum.each(esperando, &GenServer.reply(&1, normalizar(resultado)))
  end

  defp normalizar({:ok, valor}), do: {:ok, valor}
  defp normalizar({:error, {:servicio, _} = error}), do: {:error, error}
  defp normalizar(_resultado), do: {:error, {:servicio, "razonador"}}
end

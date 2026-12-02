defmodule Halley.Procesador do
  use GenServer

  def start_link(_) do
    GenServer.start_link(__MODULE__, 100, name: __MODULE__)
  end

  def init(espera) do
    send(self(), :trabajar)
    {:ok, espera}
  end

  def handle_info(:trabajar, espera) do
    proxima =
      case GenServer.call(Halley.Cola, :primera) do
        :empty ->
          100

        {:value, {id, item}} ->
          with {:ok, validada} <-
                 Halley.Remoto.post(
                   8081,
                   "/validar-lectura",
                   Map.take(item, ["fuente", "linea", "evidencia_id"])
                 ),
               {:ok, _aceptada} <-
                 Halley.Remoto.post(
                   8080,
                   "/evidencia/lectura",
                   Map.merge(item, validada)
                 ) do
            :ok = GenServer.call(Halley.Cola, {:sale, id})
            1
          else
            _ ->
              min(max(100, espera * 2), 5_000)
          end
      end

    Process.send_after(self(), :trabajar, proxima)
    {:noreply, proxima}
  end
end

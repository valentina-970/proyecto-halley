defmodule Halley.Procesador do
  use GenServer

  def start_link(_) do
    GenServer.start_link(__MODULE__, 100, name: __MODULE__)
  end

  @impl true
  def init(espera) do
    send(self(), :trabajar)
    {:ok, espera}
  end

  @impl true
  def handle_info(:trabajar, espera) do
    proxima =
      case GenServer.call(Halley.Cola, :primera) do
        :empty ->
          100

        {:value, {id, item}} ->
          case procesar(item) do
            {:ok, aceptada} ->
              Halley.Version.invalidar()

              Halley.Suscripciones.impacto(
                Map.get(aceptada, "afecta", %{}),
                Map.get(aceptada, "version")
              )

              :ok = GenServer.call(Halley.Cola, {:sale, id})
              1

            :error ->
              min(max(100, espera * 2), 5_000)
          end
      end

    Process.send_after(self(), :trabajar, proxima)
    {:noreply, proxima}
  end

  defp procesar(item) do
    with {:ok, validada} when is_map(validada) <-
           Halley.Remoto.post(
             8081,
             "/validar-lectura",
             Map.take(item, ["fuente", "linea", "evidencia_id"])
           ),
         {:ok, aceptada} when is_map(aceptada) <-
           Halley.Remoto.post(
             8080,
             "/evidencia/lectura",
             Map.merge(item, validada)
           ) do
      {:ok, aceptada}
    else
      _error -> :error
    end
  end
end

defmodule Halley.Cargador do
  def ejecutar!(directorio) do
    with {:ok, lote} <-
           Halley.Remoto.post(8081, "/integrar", %{"directorio" => Path.expand(directorio)}),
         {:ok, %{"version" => version}} <-
           Halley.Remoto.post(8080, "/evidencia/lote", lote) do
      version
    else
      error -> raise "No se cargó la evidencia: #{inspect(error)}"
    end
  end
end

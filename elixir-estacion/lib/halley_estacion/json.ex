defmodule Halley.Json do
  @moduledoc """
  Normaliza preguntas JSON para usarlas como clave de coalescencia.
  """

  def normalizar(%{} = mapa) do
    mapa
    |> Enum.map(fn {clave, valor} -> {clave, normalizar(valor)} end)
    |> Enum.sort_by(fn {clave, _valor} -> clave end)
  end

  def normalizar(lista) when is_list(lista), do: Enum.map(lista, &normalizar/1)

  def normalizar(otro), do: otro
end

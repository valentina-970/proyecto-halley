defmodule Halley.Consultas do
  @moduledoc """
  Coordina trabajadores temporales para compartir una misma consulta.
  """

  def pedir(clave, trabajo, intentos \\ 1) do
    case DynamicSupervisor.start_child(
           Halley.ConsultasSup,
           {Halley.Consulta, {clave, trabajo}}
         ) do
      {:ok, pid} ->
        esperar(pid, clave, trabajo, intentos)

      {:error, {:already_started, pid}} ->
        esperar(pid, clave, trabajo, intentos)

      {:error, _razon} ->
        {:error, {:servicio, "razonador"}}
    end
  end

  def activos do
    case DynamicSupervisor.count_children(Halley.ConsultasSup) do
      %{active: activos} -> activos
      _ -> 0
    end
  end

  defp esperar(pid, clave, trabajo, intentos) do
    GenServer.call(pid, :respuesta, 12_000)
  catch
    :exit, {:noproc, _} when intentos > 0 ->
      pedir(clave, trabajo, intentos - 1)

    :exit, _razon ->
      {:error, {:servicio, "razonador"}}
  end
end

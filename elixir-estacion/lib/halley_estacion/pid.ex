defmodule Halley.Pid do
  use GenServer

  @servicio "elixir"

  def start_link(_) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @impl true
  def init(_) do
    ruta = ruta_pid()
    File.mkdir_p!(Path.dirname(ruta))
    File.write!(ruta, System.pid())
    {:ok, ruta}
  end

  @impl true
  def terminate(_razon, ruta) do
    File.rm(ruta)
    :ok
  end

  defp ruta_pid do
    Path.join([raiz(), "trabajo", "pids", @servicio <> ".pid"])
  end

  defp raiz do
    buscar(File.cwd!())
  end

  defp buscar(dir) do
    if File.exists?(Path.join(dir, "docker-compose.yml")) or
         File.dir?(Path.join(dir, "datos")) do
      dir
    else
      padre = Path.dirname(dir)
      if padre == dir, do: File.cwd!(), else: buscar(padre)
    end
  end
end

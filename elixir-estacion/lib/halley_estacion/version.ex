defmodule Halley.Version do
  use GenServer

  def start_link(_) do
    GenServer.start_link(__MODULE__, %{version: nil}, name: __MODULE__)
  end

  def version do
    case GenServer.call(__MODULE__, :version) do
      nil -> refrescar()
      version -> version
    end
  end

  def refrescar do
    GenServer.call(__MODULE__, :refrescar)
  end

  def invalidar do
    GenServer.cast(__MODULE__, :invalidar)
  end

  def snapshot(modo) when modo in ["original", "corregida"] do
    with version when is_integer(version) <- version(),
         {:ok, snapshot} <-
           Halley.Remoto.get(8080, "/snapshot", version: version, evidencia: modo) do
      {:ok, snapshot}
    else
      _ -> {:error, {:servicio, "custodio"}}
    end
  end

  def snapshot(_modo), do: {:error, :modo_invalido}

  @impl true
  def init(estado), do: {:ok, estado}

  @impl true
  def handle_call(:version, _desde, estado) do
    {:reply, estado.version, estado}
  end

  def handle_call(:refrescar, _desde, estado) do
    version = consultar_version()
    {:reply, version, %{estado | version: version}}
  end

  @impl true
  def handle_cast(:invalidar, estado) do
    {:noreply, %{estado | version: nil}}
  end

  defp consultar_version do
    case Halley.Remoto.get(8080, "/estado") do
      {:ok, %{"evidencias" => evidencias, "correcciones" => correcciones}}
      when is_integer(evidencias) and is_integer(correcciones) ->
        evidencias + correcciones

      {:ok, %{"version" => version}} ->
        entero(version)

      _ ->
        nil
    end
  end

  defp entero(version) when is_integer(version), do: version

  defp entero(version) when is_binary(version) do
    case String.split(version, "-", parts: 2) do
      [evidencias, correcciones] ->
        sumar(evidencias, correcciones)

      [evidencias] ->
        sumar(evidencias, "0")

      _ ->
        nil
    end
  end

  defp entero(_version), do: nil

  defp sumar(evidencias, correcciones) do
    with {e, ""} <- Integer.parse(evidencias),
         {c, ""} <- Integer.parse(correcciones) do
      e + c
    else
      _ -> nil
    end
  end
end

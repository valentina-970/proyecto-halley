
defmodule Halley.Cola do
  use GenServer

  def start_link(_) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  def init(_) do
    dir = Path.expand("cola", File.cwd!())
    File.mkdir_p!(dir)

    opts = [
      name: :lecturas,
      file: String.to_charlist(Path.join(dir, "lecturas.log")),
      type: :halt,
      format: :internal
    ]

    case :disk_log.open(opts) do
      {:ok, :lecturas} ->
        {:ok, leer(:start, inicial())}

      {:repaired, :lecturas, _, {:badbytes, 0}} ->
        {:ok, leer(:start, inicial())}

      error ->
        {:stop, {:log_no_disponible, error}}
    end
  end

  defp inicial do
    %{
      n: 0,
      ok: 0,
      cola: :queue.new(),
      claves: %{}
    }
  end

  defp leer(cursor, estado) do
    case :disk_log.chunk(:lecturas, cursor) do
      :eof ->
        estado

      {:error, razon} ->
        raise "Error leyendo cola: #{inspect(razon)}"

      {siguiente, entradas} ->
        nuevo_estado =
          Enum.reduce(entradas, estado, &aplicar/2)

        leer(siguiente, nuevo_estado)
    end
  end

  defp aplicar({:entra, id, item}, estado) do
    clave = Map.get(item, "clave")

    claves =
      if is_binary(clave) do
        Map.put(estado.claves, clave, id)
      else
        estado.claves
      end

    %{
      estado
      | n: id,
        cola: :queue.in({id, item}, estado.cola),
        claves: claves
    }
  end

  defp aplicar({:sale, id}, estado) do
    {{:value, {^id, _}}, resto} =
      :queue.out(estado.cola)

    %{
      estado
      | ok: estado.ok + 1,
        cola: resto
    }
  end

  defp guardar(entrada, estado, respuesta) do
    :ok = :disk_log.log(:lecturas, entrada)
    :ok = :disk_log.sync(:lecturas)

    nuevo_estado = aplicar(entrada, estado)

    {:reply, respuesta, nuevo_estado}
  end

  def handle_call(
        {:entra, %{"fuente" => fuente, "linea" => linea} = valor},
        _,
        estado
      ) do
    clave =
      :crypto.hash(:sha256, fuente <> "\n" <> linea)
      |> Base.encode16(case: :lower)

    if Map.has_key?(estado.claves, clave) do
      {:reply, {:duplicada, clave}, estado}
    else
      if estado.n - estado.ok >= 10_000 do
        {:reply, :llena, estado}
      else
        evidencia_id =
          "raw-" <> fuente <> "-" <> String.slice(clave, 0, 10)

        item =
          valor
          |> Map.put("clave", clave)
          |> Map.put("evidencia_id", evidencia_id)

        entrada = {:entra, estado.n + 1, item}

        guardar(entrada, estado, {:ok, clave})
      end
    end
  end

  def handle_call(:primera, _, estado) do
    {:reply, :queue.peek(estado.cola), estado}
  end

  def handle_call({:sale, id}, _, estado) do
    guardar({:sale, id}, estado, :ok)
  end

  def handle_call(:estado, _, estado) do
    respuesta = %{
      recibidas: estado.n,
      entregadas: estado.ok,
      pendientes: estado.n - estado.ok
    }

    {:reply, respuesta, estado}
  end
end

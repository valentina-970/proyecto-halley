defmodule Halley.Cola do
  use GenServer

  def start_link(_) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @impl true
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
      claves: %{},
      ok_ids: MapSet.new()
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
    if MapSet.member?(estado.ok_ids, id) do
      estado
    else
      clave = Map.get(item, "clave")

      claves =
        if is_binary(clave) do
          Map.put(estado.claves, clave, id)
        else
          estado.claves
        end

      %{
        estado
        | n: max(estado.n, id),
          cola: :queue.in({id, item}, estado.cola),
          claves: claves
      }
    end
  end

  defp aplicar({:sale, id}, estado) do
    if MapSet.member?(estado.ok_ids, id) do
      estado
    else
      case :queue.out(estado.cola) do
        {{:value, {^id, _item}}, resto} ->
          entregar(estado, id, resto)

        _ ->
          antes = :queue.len(estado.cola)
          resto = :queue.filter(fn {identificador, _item} -> identificador != id end, estado.cola)

          if :queue.len(resto) < antes do
            entregar(estado, id, resto)
          else
            estado
          end
      end
    end
  end

  defp entregar(estado, id, resto) do
    %{
      estado
      | ok: estado.ok + 1,
        cola: resto,
        ok_ids: MapSet.put(estado.ok_ids, id)
    }
  end

  defp guardar(entrada, estado, respuesta) do
    :ok = :disk_log.log(:lecturas, entrada)
    :ok = :disk_log.sync(:lecturas)

    nuevo_estado = aplicar(entrada, estado)

    {:reply, respuesta, nuevo_estado}
  end

  @impl true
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
    if MapSet.member?(estado.ok_ids, id) do
      {:reply, :ok, estado}
    else
      guardar({:sale, id}, estado, :ok)
    end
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

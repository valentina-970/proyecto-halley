defmodule Halley.Suscripciones do
  use GenServer

  @modos ["original", "corregida"]

  def start_link(_) do
    GenServer.start_link(__MODULE__, inicial(), name: __MODULE__)
  end

  def registrar(investigador, pregunta, modo)
      when is_binary(investigador) and is_map(pregunta) and modo in @modos do
    case Halley.Investigadores.evaluar(pregunta, modo) do
      {:ok, %{version: version, respuesta: respuesta}} ->
        GenServer.call(
          __MODULE__,
          {:registrar, investigador, pregunta, modo, version, respuesta}
        )

      error ->
        error
    end
  end

  def registrar(_investigador, _pregunta, _modo), do: {:error, :modo_invalido}

  def impacto(afecta, version) when is_map(afecta) do
    GenServer.cast(__MODULE__, {:impacto, afecta, version})
  end

  def impacto(_afecta, _version), do: :ok

  def tomar_alerta(investigador) do
    GenServer.call(__MODULE__, {:tomar_alerta, investigador})
  end

  def tomar_alertas(investigador) do
    GenServer.call(__MODULE__, {:tomar_alertas, investigador})
  end

  def suscripciones do
    GenServer.call(__MODULE__, :suscripciones)
  end

  def relevante?(pregunta, afecta) when is_map(pregunta) and is_map(afecta) do
    modulos = dimensiones(pregunta, ["modulo", "a", "b", "origen", "destino"])
    personas = dimensiones(pregunta, ["persona"])
    afecta_modulos = dimensiones(afecta, ["modulos"])
    afecta_personas = dimensiones(afecta, ["personas"])

    sin_dimensiones = modulos == [] and personas == []
    afecta_vacia = afecta_modulos == [] and afecta_personas == []

    sin_dimensiones or afecta_vacia or
      ((Enum.any?(modulos, &(&1 in afecta_modulos)) or
          Enum.any?(personas, &(&1 in afecta_personas))) and
         solapa_tiempo?(pregunta, afecta))
  end

  def relevante?(_pregunta, _afecta), do: false

  def firma(respuesta) when is_map(respuesta) do
    evidencia =
      respuesta
      |> Map.get("evidencia", [])
      |> List.wrap()
      |> Enum.map(&a_texto/1)
      |> Enum.sort()

    {Map.get(respuesta, "resultado", "desconocido"), evidencia}
  end

  def firma(_respuesta), do: {"desconocido", []}

  @impl true
  def init(estado), do: {:ok, estado}

  @impl true
  def handle_call(
        {:registrar, investigador, pregunta, modo, version, respuesta},
        _desde,
        estado
      ) do
    id = "s-" <> Integer.to_string(estado.seq + 1)

    suscripcion = %{
      id: id,
      investigador: investigador,
      pregunta: pregunta,
      modo: modo,
      firma: firma(respuesta),
      version: version
    }

    nuevo_estado = %{
      estado
      | seq: estado.seq + 1,
        suscripciones: Map.put(estado.suscripciones, id, suscripcion),
        colas: Map.put_new(estado.colas, investigador, :queue.new())
    }

    {:reply, {:ok, %{suscripcion: id, respuesta: respuesta}}, nuevo_estado}
  end

  def handle_call({:tomar_alerta, investigador}, _desde, estado) do
    case Map.get(estado.colas, investigador, :queue.new()) do
      cola ->
        case :queue.out(cola) do
          {{:value, alerta}, resto} ->
            {:reply, {:ok, alerta}, %{estado | colas: Map.put(estado.colas, investigador, resto)}}

          {:empty, _} ->
            {:reply, :vacio, estado}
        end
    end
  end

  def handle_call({:tomar_alertas, investigador}, _desde, estado) do
    cola = Map.get(estado.colas, investigador, :queue.new())
    alertas = :queue.to_list(cola)

    {:reply, alertas, %{estado | colas: Map.put(estado.colas, investigador, :queue.new())}}
  end

  def handle_call(:suscripciones, _desde, estado) do
    {:reply, estado.suscripciones, estado}
  end

  @impl true
  def handle_cast({:impacto, afecta, version}, estado) do
    send(self(), {:reevaluar, afecta, version})
    {:noreply, estado}
  end

  @impl true
  def handle_info({:reevaluar, afecta, version}, estado) do
    nuevo_estado =
      Enum.reduce(estado.suscripciones, estado, fn {_id, suscripcion}, acc ->
        cond do
          not relevante?(suscripcion.pregunta, afecta) ->
            acc

          MapSet.member?(acc.enviadas, {suscripcion.id, componentes(version)}) ->
            acc

          version_menor?(version, suscripcion.version) ->
            acc

          true ->
            reevaluar(suscripcion, afecta, version, acc)
        end
      end)

    {:noreply, nuevo_estado}
  end

  defp reevaluar(suscripcion, _afecta, version_impacto, estado) do
    case Halley.Investigadores.evaluar(suscripcion.pregunta, suscripcion.modo) do
      {:ok, %{version: version, respuesta: respuesta}} ->
        nueva_firma = firma(respuesta)

        if nueva_firma == suscripcion.firma do
          marcar(estado, suscripcion, version_impacto)
        else
          alerta = %{
            suscripcion: suscripcion.id,
            investigador: suscripcion.investigador,
            pregunta: suscripcion.pregunta,
            version: version,
            antes: elem(suscripcion.firma, 0),
            ahora: elem(nueva_firma, 0),
            respuesta: respuesta
          }

          colas =
            Map.update(
              estado.colas,
              suscripcion.investigador,
              :queue.from_list([alerta]),
              &:queue.in(alerta, &1)
            )

          actualizada = %{suscripcion | firma: nueva_firma, version: version}

          estado
          |> Map.put(:suscripciones, Map.put(estado.suscripciones, suscripcion.id, actualizada))
          |> Map.put(:colas, colas)
          |> marcar(suscripcion, version_impacto)
        end

      _error ->
        estado
    end
  end

  defp marcar(estado, suscripcion, version) do
    %{
      estado
      | enviadas: MapSet.put(estado.enviadas, {suscripcion.id, componentes(version)})
    }
  end

  defp inicial do
    %{
      suscripciones: %{},
      colas: %{},
      enviadas: MapSet.new(),
      seq: 0
    }
  end

  defp dimensiones(mapa, campos) do
    campos
    |> Enum.flat_map(fn campo -> List.wrap(Map.get(mapa, campo)) end)
    |> Enum.reject(&is_nil/1)
    |> Enum.map(&a_texto/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp a_texto(nil), do: ""

  defp a_texto(valor) when is_binary(valor), do: valor

  defp a_texto(valor) when is_number(valor), do: to_string(valor)

  defp a_texto(%{} = valor) do
    valor
    |> Map.get("id", Map.get(valor, "nombre", ""))
    |> a_texto()
  end

  defp a_texto(valor), do: to_string(valor)

  defp solapa_tiempo?(pregunta, afecta) do
    inicio_pregunta = instante(Map.get(pregunta, "desde") || Map.get(pregunta, "t"))
    fin_pregunta = instante(Map.get(pregunta, "hasta") || Map.get(pregunta, "desde"))
    inicio_afecta = instante(Map.get(afecta, "desde"))
    fin_afecta = instante(Map.get(afecta, "hasta") || Map.get(afecta, "desde"))

    case {inicio_pregunta, fin_pregunta, inicio_afecta, fin_afecta} do
      {qi, qf, ai, af}
      when not is_nil(qi) and not is_nil(qf) and not is_nil(ai) and not is_nil(af) ->
        DateTime.compare(qi, af) != :gt and DateTime.compare(qf, ai) != :lt

      _ ->
        true
    end
  end

  defp instante(nil), do: nil

  defp instante(ts) when is_binary(ts) do
    case DateTime.from_iso8601(ts) do
      {:ok, fecha, _desfase} -> fecha
      _ -> nil
    end
  end

  defp instante(_ts), do: nil

  defp version_menor?(nueva, actual) do
    case {componentes(nueva), componentes(actual)} do
      {nil, _} -> false
      {_, nil} -> false
      {componentes_nueva, componentes_actual} -> componentes_nueva < componentes_actual
    end
  end

  defp componentes(version) when is_integer(version), do: {version, 0}

  defp componentes(version) when is_binary(version) do
    case String.split(version, "-", parts: 2) do
      [evidencias, correcciones] ->
        con_enteros(evidencias, correcciones)

      [evidencias] ->
        con_enteros(evidencias, "0")

      _ ->
        nil
    end
  end

  defp componentes(_version), do: nil

  defp con_enteros(evidencias, correcciones) do
    with {e, ""} <- Integer.parse(evidencias),
         {c, ""} <- Integer.parse(correcciones) do
      {e, c}
    else
      _ -> nil
    end
  end
end

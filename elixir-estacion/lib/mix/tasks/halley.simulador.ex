defmodule Mix.Tasks.Halley.Simulador do
  use Mix.Task

  @shortdoc "Emite lecturas de ejemplo hacia la Estación Elixir"
  @moduledoc """
  Simula la recepción de tarjetas, temperatura y presencia.

      mix halley.simulador --velocidad 100
      mix halley.simulador --intervalo-ms 500 --modo sucio
  """

  @switches [velocidad: :integer, intervalo_ms: :integer, modo: :string, datos: :string]

  @impl true
  def run(args) do
    Application.ensure_all_started(:req)

    {opciones, _resto, _invalidas} =
      OptionParser.parse(args, strict: @switches)

    velocidad = Keyword.get(opciones, :velocidad, 100)
    intervalo = Keyword.get(opciones, :intervalo_ms)
    modo = Keyword.get(opciones, :modo, "repeticion")
    datos = Keyword.get(opciones, :datos, Path.join(raiz(), "datos"))

    if velocidad not in [1, 10, 100] do
      Mix.raise("--velocidad debe ser 1, 10 o 100")
    end

    if modo not in ["repeticion", "sucio"] do
      Mix.raise("--modo debe ser repeticion o sucio")
    end

    secuencia = leer_secuencia(datos)
    secuencia = if modo == "sucio", do: ensuciar(secuencia), else: secuencia

    if secuencia == [] do
      Mix.raise("No hay filas simulables en #{datos}")
    end

    Mix.shell().info("Emitiendo #{length(secuencia)} lecturas (modo #{modo})")
    emitir_secuencia(secuencia, velocidad, intervalo)
  end

  defp emitir_secuencia(secuencia, velocidad, intervalo) do
    Enum.reduce(secuencia, nil, fn lectura, anterior ->
      if anterior do
        esperar(anterior.tiempo, lectura.tiempo, velocidad, intervalo)
      end

      emitir(lectura.fuente, lectura.linea)
      lectura
    end)

    Mix.shell().info("Simulación terminada")
  end

  defp esperar(_anterior, _actual, _velocidad, intervalo) when is_integer(intervalo) do
    Process.sleep(intervalo)
  end

  defp esperar(anterior, actual, velocidad, _intervalo) do
    milisegundos = max(0, actual - anterior) * 1_000 / velocidad
    Process.sleep(round(milisegundos))
  end

  defp emitir(fuente, linea) do
    case Req.post(
           "http://127.0.0.1:8083/lectura",
           json: %{fuente: fuente, linea: linea},
           retry: false,
           receive_timeout: 3_000,
           connect_options: [timeout: 1_000]
         ) do
      {:ok, %{status: 202}} ->
        :ok

      {:ok, %{status: 503, headers: headers}} ->
        segundos =
          headers
          |> Map.get("retry-after", ["1"])
          |> List.first("1")
          |> String.to_integer()

        Process.sleep(segundos * 1_000)
        emitir(fuente, linea)

      otro ->
        Mix.raise("El simulador no pudo emitir: #{inspect(otro)}")
    end
  end

  defp leer_secuencia(datos) do
    [
      leer_tarjetas(Path.join(datos, "tarjetas.csv")),
      leer_temperatura(Path.join(datos, "temperatura.csv")),
      leer_presencia(Path.join(datos, "presencia.csv"))
    ]
    |> List.flatten()
    |> Enum.sort_by(fn lectura -> {lectura.tiempo, lectura.fuente, lectura.ordinal} end)
  end

  defp leer_tarjetas(ruta) do
    leer_lineas(ruta, fn linea, ordinal ->
      case String.split(linea, ",", parts: 2) do
        [hora, _resto] ->
          case DateTime.from_iso8601(hora) do
            {:ok, fecha, _desfase} ->
              %{
                fuente: "tarjetas",
                linea: linea,
                tiempo: DateTime.to_unix(fecha),
                ordinal: ordinal
              }

            _ ->
              nil
          end

        _ ->
          nil
      end
    end)
  end

  defp leer_temperatura(ruta) do
    leer_lineas(ruta, fn linea, ordinal ->
      case String.split(linea, ";", parts: 2) do
        [epoch, _resto] ->
          with {segundos, ""} <- Integer.parse(epoch),
               {:ok, _fecha} <- DateTime.from_unix(segundos) do
            %{fuente: "temperatura", linea: linea, tiempo: segundos, ordinal: ordinal}
          else
            _ -> nil
          end

        _ ->
          nil
      end
    end)
  end

  defp leer_presencia(ruta) do
    leer_lineas(ruta, fn linea, ordinal ->
      case String.split(linea, ";") do
        [fecha, hora | _resto] ->
          with {:ok, tiempo} <- instante_presencia(fecha, hora) do
            %{fuente: "presencia", linea: linea, tiempo: tiempo, ordinal: ordinal}
          else
            _ -> nil
          end

        _ ->
          nil
      end
    end)
  end

  defp instante_presencia(fecha, hora) do
    with [dia, mes, anio] <- String.split(fecha, "/"),
         [horas, minutos] <- String.split(hora, "."),
         {:ok, instante} <-
           NaiveDateTime.from_iso8601("#{anio}-#{mes}-#{dia}T#{horas}:#{minutos}:00"),
         {:ok, fecha_hora} <- DateTime.from_naive(instante, "Etc/UTC") do
      {:ok, DateTime.to_unix(fecha_hora)}
    end
  end

  defp leer_lineas(ruta, convertir) do
    if File.exists?(ruta) do
      ruta
      |> File.stream!()
      |> Stream.map(&String.replace(&1, ~r/\r?\n$/, ""))
      |> Stream.reject(&(&1 == ""))
      |> Stream.drop(1)
      |> Stream.with_index(1)
      |> Stream.flat_map(fn {linea, ordinal} ->
        case convertir.(linea, ordinal) do
          nil -> []
          lectura -> [lectura]
        end
      end)
      |> Enum.to_list()
    else
      []
    end
  end

  defp ensuciar(secuencia) do
    secuencia
    |> Enum.with_index()
    |> Enum.flat_map(fn {lectura, indice} ->
      repetida = if indice == 2, do: [lectura], else: []

      truncada =
        if indice == 4 do
          [
            %{
              lectura
              | linea:
                  String.slice(lectura.linea, 0, max(1, div(String.length(lectura.linea), 2)))
            }
          ]
        else
          []
        end

      [lectura] ++ repetida ++ truncada
    end)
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

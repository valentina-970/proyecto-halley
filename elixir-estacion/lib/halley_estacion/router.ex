defmodule Halley.Router do
  use Plug.Router

  plug(:match)

  plug(
    Plug.Parsers,
    parsers: [:json],
    json_decoder: Jason
  )

  plug(:dispatch)

  get "/salud" do
    json(conn, 200, %{
      servicio: "elixir",
      estado: "ok"
    })
  end

  get "/estado" do
    cola = GenServer.call(Halley.Cola, :estado)

    estado =
      Map.merge(cola, %{
        version: Halley.Version.version(),
        procesos_consulta: Halley.Consultas.activos()
      })

    json(conn, 200, estado)
  end

  post "/lectura" do
    case conn.body_params do
      %{"fuente" => fuente, "linea" => linea} = lectura
      when fuente in ["tarjetas", "presencia", "temperatura"] and
             is_binary(linea) ->
        case GenServer.call(Halley.Cola, {:entra, lectura}) do
          {:ok, clave} ->
            json(conn, 202, %{
              clave: clave,
              estado: "recibida"
            })

          {:duplicada, clave} ->
            json(conn, 202, %{
              clave: clave,
              estado: "duplicada"
            })

          :llena ->
            conn
            |> put_resp_header("retry-after", "2")
            |> json(503, %{error: "COLA_LLENA"})
        end

      _ ->
        json(conn, 400, %{
          error: "Se requieren fuente y linea validas"
        })
    end
  end

  post "/consultas" do
    case conn.body_params do
      %{"investigador" => investigador, "pregunta" => pregunta} = entrada
      when is_binary(investigador) and is_map(pregunta) ->
        case Halley.Investigadores.consultar(entrada) do
          {:ok, respuesta} ->
            json(conn, 200, respuesta)

          {:error, :modo_invalido} ->
            json(conn, 400, %{error: "Modo inválido"})

          {:error, {:servicio, servicio}} ->
            servicio_no_disponible(conn, servicio)

          _error ->
            servicio_no_disponible(conn, "custodio")
        end

      _ ->
        json(conn, 400, %{error: "Faltan investigador o pregunta"})
    end
  end

  post "/correcciones" do
    case conn.body_params do
      %{} = correccion when map_size(correccion) > 0 ->
        case Halley.Remoto.post(8080, "/correcciones", correccion) do
          {:ok, respuesta} ->
            Halley.Version.invalidar()

            Halley.Suscripciones.impacto(
              %{"modulos" => [], "personas" => [], "desde" => nil, "hasta" => nil},
              Map.get(respuesta, "version")
            )

            json(conn, 200, respuesta)

          _error ->
            servicio_no_disponible(conn, "custodio")
        end

      _ ->
        json(conn, 400, %{error: "Corrección inválida"})
    end
  end

  post "/suscripciones" do
    case conn.body_params do
      %{"investigador" => investigador, "pregunta" => pregunta} = entrada
      when is_binary(investigador) and is_map(pregunta) ->
        modo = Map.get(entrada, "evidencia", "original")

        case Halley.Suscripciones.registrar(investigador, pregunta, modo) do
          {:ok, respuesta} ->
            json(conn, 200, respuesta)

          {:error, :modo_invalido} ->
            json(conn, 400, %{error: "Modo inválido"})

          {:error, {:servicio, servicio}} ->
            servicio_no_disponible(conn, servicio)

          _error ->
            servicio_no_disponible(conn, "custodio")
        end

      _ ->
        json(conn, 400, %{error: "Faltan investigador o pregunta"})
    end
  end

  get "/alertas" do
    case conn.query_params["investigador"] do
      nil ->
        json(conn, 400, %{error: "Falta investigador"})

      investigador ->
        json(conn, 200, %{alertas: Halley.Suscripciones.tomar_alertas(investigador)})
    end
  end

  get "/alertas/stream" do
    case conn.query_params["investigador"] do
      nil ->
        json(conn, 400, %{error: "Falta investigador"})

      investigador ->
        conn =
          conn
          |> put_resp_content_type("text/event-stream")
          |> put_resp_header("cache-control", "no-cache")
          |> put_resp_header("connection", "keep-alive")
          |> send_chunked(200)

        transmitir(conn, investigador, 0)
    end
  end

  match _ do
    json(conn, 404, %{error: "Ruta desconocida"})
  end

  defp transmitir(conn, investigador, latidos) do
    case Halley.Suscripciones.tomar_alerta(investigador) do
      {:ok, alerta} ->
        case chunk(conn, "data: " <> Jason.encode!(alerta) <> "\n\n") do
          {:ok, conn} -> transmitir(conn, investigador, 0)
          {:error, _razon} -> conn
        end

      :vacio ->
        Process.sleep(500)
        latidos = latidos + 1

        if latidos >= 30 do
          case chunk(conn, ": latido\n\n") do
            {:ok, conn} -> transmitir(conn, investigador, 0)
            {:error, _razon} -> conn
          end
        else
          transmitir(conn, investigador, latidos)
        end
    end
  end

  defp servicio_no_disponible(conn, servicio) do
    json(conn, 503, %{
      estado: "SERVICIO_NO_DISPONIBLE",
      servicio: servicio
    })
  end

  defp json(conn, status, contenido) do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(status, Jason.encode!(contenido))
  end
end

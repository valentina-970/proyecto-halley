defmodule Halley.Router do
  use Plug.Router

  plug(:match)

  plug(Plug.Parsers,
    parsers: [:json],
    json_decoder: Jason
  )

  plug(:dispatch)

  defp json(conn, status, contenido) do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(status, Jason.encode!(contenido))
  end

  # Verificar que el servicio este funcionando
  get "/salud" do
    json(conn, 200, %{
      servicio: "elixir",
      estado: "ok"
    })
  end

  # Consultar el estado de la cola
  get "/estado" do
    estado = GenServer.call(Halley.Cola, :estado)

    json(conn, 200, estado)
  end

  # Recibir una lectura
  post "/lectura" do
    case conn.body_params do
      %{"fuente" => fuente, "linea" => linea} = lectura
      when fuente in [
             "tarjetas",
             "presencia",
             "temperatura",
             "energia",
             "radio",
             "bitacora"
           ] and is_binary(linea) ->
        case GenServer.call(Halley.Cola, {:entra, lectura}) do
          :ok ->
            json(conn, 202, %{
              aceptada: true
            })

          :llena ->
            conn
            |> put_resp_header("retry-after", "2")
            |> json(503, %{
              error: "COLA_LLENA"
            })
        end

      _ ->
        json(conn, 400, %{
          error: "Se requieren fuente y linea validas"
        })
    end
  end

  # Ruta inexistente
  match _ do
    json(conn, 404, %{
      error: "Ruta desconocida"
    })
  end
end

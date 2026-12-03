
defmodule Halley.Router do
  use Plug.Router

  plug(:match)

  plug(
    Plug.Parsers,
    parsers: [:json],
    json_decoder: Jason
  )

  plug(:dispatch)

  defp json(conn, status, contenido) do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(status, Jason.encode!(contenido))
  end

  get "/salud" do
    json(conn, 200, %{
      servicio: "elixir",
      estado: "ok"
    })
  end

  get "/estado" do
    estado = GenServer.call(Halley.Cola, :estado)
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

  match _ do
    json(conn, 404, %{error: "Ruta desconocida"})
  end
end

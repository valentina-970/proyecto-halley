defmodule HalleyEstacionTest do
  use ExUnit.Case, async: false

  import Plug.Conn
  import Plug.Test

  defp enviar_solicitud(conn) do
    Halley.Router.call(conn, Halley.Router.init([]))
  end

  test "el servicio responde correctamente en /salud" do
    respuesta =
      conn(:get, "/salud")
      |> enviar_solicitud()

    assert respuesta.status == 200

    contenido = Jason.decode!(respuesta.resp_body)

    assert contenido["servicio"] == "elixir"
    assert contenido["estado"] == "ok"
  end

  test "acepta una lectura de temperatura" do
    estado_anterior = GenServer.call(Halley.Cola, :estado)

    lectura = %{
      "fuente" => "temperatura",
      "linea" => "prueba-#{System.unique_integer([:positive])}"
    }

    respuesta =
      conn(:post, "/lectura", Jason.encode!(lectura))
      |> put_req_header("content-type", "application/json")
      |> enviar_solicitud()

    assert respuesta.status == 202

    contenido = Jason.decode!(respuesta.resp_body)
    assert contenido["aceptada"] == true

    estado_nuevo = GenServer.call(Halley.Cola, :estado)

    assert estado_nuevo.recibidas == estado_anterior.recibidas + 1
    assert estado_nuevo.pendientes == estado_anterior.pendientes + 1
  end

  test "rechaza una fuente no permitida" do
    lectura = %{
      "fuente" => "desconocida",
      "linea" => "prueba"
    }

    respuesta =
      conn(:post, "/lectura", Jason.encode!(lectura))
      |> put_req_header("content-type", "application/json")
      |> enviar_solicitud()

    assert respuesta.status == 400

    contenido = Jason.decode!(respuesta.resp_body)
    assert contenido["error"] == "Se requieren fuente y linea validas"
  end

  test "rechaza una lectura sin los campos necesarios" do
    lectura = %{
      "fuente" => "temperatura"
    }

    respuesta =
      conn(:post, "/lectura", Jason.encode!(lectura))
      |> put_req_header("content-type", "application/json")
      |> enviar_solicitud()

    assert respuesta.status == 400
  end

  test "responde 404 cuando la ruta no existe" do
    respuesta =
      conn(:get, "/ruta-inexistente")
      |> enviar_solicitud()

    assert respuesta.status == 404

    contenido = Jason.decode!(respuesta.resp_body)
    assert contenido["error"] == "Ruta desconocida"
  end

  test "consulta correctamente el estado de la cola" do
    respuesta =
      conn(:get, "/estado")
      |> enviar_solicitud()

    assert respuesta.status == 200

    contenido = Jason.decode!(respuesta.resp_body)

    assert is_integer(contenido["recibidas"])
    assert is_integer(contenido["entregadas"])
    assert is_integer(contenido["pendientes"])
  end
end

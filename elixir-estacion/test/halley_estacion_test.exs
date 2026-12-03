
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

    assert is_binary(contenido["clave"])
    assert String.length(contenido["clave"]) == 64
    assert contenido["estado"] == "recibida"
  end

  test "una lectura repetida no se almacena nuevamente" do
    lectura = %{
      "fuente" => "temperatura",
      "linea" => "duplicada-#{System.unique_integer([:positive])}"
    }

    enviar = fn ->
      conn(:post, "/lectura", Jason.encode!(lectura))
      |> put_req_header("content-type", "application/json")
      |> enviar_solicitud()
    end

    primera = enviar.()
    segunda = enviar.()

    assert primera.status == 202
    assert segunda.status == 202

    contenido_primero = Jason.decode!(primera.resp_body)
    contenido_segundo = Jason.decode!(segunda.resp_body)

    assert contenido_primero["clave"] == contenido_segundo["clave"]
    assert contenido_primero["estado"] == "recibida"
    assert contenido_segundo["estado"] == "duplicada"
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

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
    assert is_integer(contenido["procesos_consulta"])
    assert is_nil(contenido["version"]) or is_integer(contenido["version"])
  end

  test "rechaza una consulta sin investigador" do
    respuesta =
      conn(:post, "/consultas", Jason.encode!(%{"pregunta" => %{"tipo" => "quien_en_modulo"}}))
      |> put_req_header("content-type", "application/json")
      |> enviar_solicitud()

    assert respuesta.status == 400
    assert Jason.decode!(respuesta.resp_body)["error"] == "Faltan investigador o pregunta"
  end

  test "rechaza una consulta con modo invalido" do
    consulta = %{
      "investigador" => "ana",
      "pregunta" => %{"tipo" => "quien_en_modulo", "modulo" => "GEN"},
      "evidencia" => "otra"
    }

    respuesta =
      conn(:post, "/consultas", Jason.encode!(consulta))
      |> put_req_header("content-type", "application/json")
      |> enviar_solicitud()

    assert respuesta.status == 400
    assert Jason.decode!(respuesta.resp_body)["error"] == "Modo inválido"
  end

  test "rechaza una suscripcion con modo invalido" do
    suscripcion = %{
      "investigador" => "ana",
      "pregunta" => %{"tipo" => "quien_en_modulo", "modulo" => "GEN"},
      "evidencia" => "otra"
    }

    respuesta =
      conn(:post, "/suscripciones", Jason.encode!(suscripcion))
      |> put_req_header("content-type", "application/json")
      |> enviar_solicitud()

    assert respuesta.status == 400
    assert Jason.decode!(respuesta.resp_body)["error"] == "Modo inválido"
  end

  test "rechaza alertas sin investigador" do
    respuesta =
      conn(:get, "/alertas")
      |> enviar_solicitud()

    assert respuesta.status == 400
    assert Jason.decode!(respuesta.resp_body)["error"] == "Falta investigador"
  end

  test "comparte una consulta simultanea entre dos investigadores" do
    clave = {:prueba_compartida, System.unique_integer([:positive])}

    {:ok, contador} = Agent.start_link(fn -> 0 end)

    trabajo = fn ->
      Agent.update(contador, &(&1 + 1))
      Process.sleep(200)
      {:ok, %{"resultado" => "confirmado", "evidencia" => ["ev-0007"]}}
    end

    primera = Task.async(fn -> Halley.Consultas.pedir(clave, trabajo) end)
    Process.sleep(50)
    segunda = Task.async(fn -> Halley.Consultas.pedir(clave, trabajo) end)

    assert {:ok, %{"resultado" => "confirmado"}} = Task.await(primera, 5_000)
    assert {:ok, %{"resultado" => "confirmado"}} = Task.await(segunda, 5_000)
    assert Agent.get(contador, & &1) == 1
  end

  test "normaliza preguntas equivalentes para la clave compartida" do
    una = %{"b" => 2, "a" => [%{"z" => 1, "y" => 2}]}
    otra = %{"a" => [%{"y" => 2, "z" => 1}], "b" => 2}

    assert Halley.Json.normalizar(una) == Halley.Json.normalizar(otra)
  end

  test "filtra suscripciones por modulo, persona y afectacion global" do
    afecta = %{
      "modulos" => ["GEN"],
      "personas" => ["JS-01"],
      "desde" => "2041-06-14T01:20:00Z",
      "hasta" => "2041-06-14T01:21:00Z"
    }

    assert Halley.Suscripciones.relevante?(%{"modulo" => "GEN"}, afecta)
    assert Halley.Suscripciones.relevante?(%{"persona" => "JS-01"}, afecta)
    refute Halley.Suscripciones.relevante?(%{"modulo" => "RAD"}, afecta)
    assert Halley.Suscripciones.relevante?(%{"tipo" => "quien_en_modulo"}, %{})
  end
end

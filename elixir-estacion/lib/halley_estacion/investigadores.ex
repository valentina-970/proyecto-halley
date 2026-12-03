defmodule Halley.Investigadores do
  @modos ["original", "corregida"]

  def evaluar(pregunta, modo) when is_map(pregunta) and modo in @modos do
    with {:ok, snapshot} <- Halley.Version.snapshot(modo),
         %{"version" => version} when is_integer(version) <- snapshot do
      clave = {Halley.Json.normalizar(pregunta), version, modo}

      trabajo = fn ->
        Halley.Remoto.post(8082, "/consultar", %{
          pregunta: pregunta,
          snapshot: snapshot
        })
      end

      with {:ok, respuesta} <- Halley.Consultas.pedir(clave, trabajo) do
        {:ok, %{version: version, snapshot: snapshot, respuesta: respuesta}}
      end
    else
      {:error, {:servicio, _} = error} -> {:error, error}
      {:error, :modo_invalido} -> {:error, :modo_invalido}
      _ -> {:error, {:servicio, "custodio"}}
    end
  end

  def evaluar(_pregunta, _modo), do: {:error, :modo_invalido}

  def consultar(%{"investigador" => investigador, "pregunta" => pregunta} = peticion)
      when is_binary(investigador) and is_map(pregunta) do
    modo = Map.get(peticion, "evidencia", "original")

    with true <- modo in @modos,
         {:ok, %{version: version, respuesta: respuesta}} <- evaluar(pregunta, modo),
         {:ok, %{"consulta_id" => consulta_id}} <-
           Halley.Remoto.post(8080, "/consultas", %{
             investigador: investigador,
             version: version,
             evidencia: modo,
             pregunta: pregunta,
             respuesta: respuesta
           }) do
      {:ok,
       %{
         consulta_id: consulta_id,
         version: version,
         evidencia: modo,
         respuesta: respuesta
       }}
    else
      false -> {:error, :modo_invalido}
      {:error, {:servicio, _} = error} -> {:error, error}
      {:error, :modo_invalido} -> {:error, :modo_invalido}
      _ -> {:error, {:servicio, "custodio"}}
    end
  end

  def consultar(_peticion), do: {:error, :entrada_invalida}
end

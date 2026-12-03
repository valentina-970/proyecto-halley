defmodule Halley.Remoto do
  @timeout 5_000

  def get(puerto, ruta, params \\ []) do
    "http://127.0.0.1:#{puerto}#{ruta}"
    |> Req.get(
      params: params,
      retry: false,
      receive_timeout: @timeout,
      connect_options: [timeout: @timeout]
    )
    |> responder()
  end

  def post(puerto, ruta, json) do
    "http://127.0.0.1:#{puerto}#{ruta}"
    |> Req.post(
      json: json,
      retry: false,
      receive_timeout: @timeout,
      connect_options: [timeout: @timeout]
    )
    |> responder()
  end

  defp responder({:ok, %{status: status, body: body}}) when status in 200..299 do
    {:ok, body}
  end

  defp responder({:ok, %{status: status, body: body}}) do
    {:error, {:http, status, body}}
  end

  defp responder({:error, razon}) do
    {:error, {:red, razon}}
  end
end

defmodule Halley.Remoto do
  def post(puerto, ruta, json) do
    case Req.post(
           "http://localhost:#{puerto}#{ruta}",
           json: json,
           retry: false,
           receive_timeout: 3_000,
           connect_options: [timeout: 1_000]
         ) do
      {:ok, %{status: s, body: b}} when s in 200..299 ->
        {:ok, b}

      otro ->
        {:error, otro}
    end
  end
end

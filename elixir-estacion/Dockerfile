FROM elixir:1.18-alpine
ENV MIX_ENV=prod
WORKDIR /app/estacion
COPY mix.exs mix.lock ./
RUN mix local.hex --force && mix local.rebar --force && mix deps.get --only prod && mix deps.compile
COPY lib/ lib/
RUN mix compile --warnings-as-errors
CMD ["mix", "run", "--no-halt"]

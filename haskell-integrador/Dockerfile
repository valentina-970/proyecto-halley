FROM debian:bookworm-slim AS build
RUN apt-get update && apt-get install -y --no-install-recommends ghc libghc-scotty-dev libghc-cassava-dev libghc-cryptonite-dev && rm -rf /var/lib/apt/lists/*
WORKDIR /src
COPY src/ ./
RUN ghc --make -O1 Main.hs -o /integrador

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends libgmp10 zlib1g libffi8 curl && rm -rf /var/lib/apt/lists/*
WORKDIR /app/integrador
COPY --from=build /integrador /usr/local/bin/integrador
CMD ["integrador"]

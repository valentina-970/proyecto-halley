#!/usr/bin/env bash
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$RAIZ"

SOLO_ELIXIR=0
if [[ "${1:-}" == "--solo-elixir" ]]; then
    SOLO_ELIXIR=1
fi

if [[ -f .env ]]; then
    set -a
    # shellcheck disable=SC1091
    source .env
    set +a
fi

export MYSQL_APP_USER="${MYSQL_APP_USER:-custodio}"
export MYSQL_APP_PASSWORD="${MYSQL_APP_PASSWORD:-custodio}"

mkdir -p logs .run trabajo/pids

SALUD() {
    curl -fsS --max-time 1 "http://127.0.0.1:$1/salud" >/dev/null 2>&1
}

INICIAR() {
    local nombre="$1" carpeta="$2" puerto="$3"
    shift 3

    if SALUD "$puerto"; then
        echo "$nombre ya responde en $puerto."
        return
    fi

    local lanzador=()
    if command -v setsid >/dev/null 2>&1; then
        lanzador=(setsid)
    fi

    (
        cd "$RAIZ/$carpeta"
        "${lanzador[@]}" "$@" >"$RAIZ/logs/$nombre.log" 2>&1 &
        echo $! >"$RAIZ/.run/$nombre.pid"
    )

    local pid
    pid="$(cat "$RAIZ/.run/$nombre.pid")"

    for _ in $(seq 1 90); do
        if SALUD "$puerto"; then
            echo "$nombre listo en $puerto."
            return
        fi

        if ! kill -0 "$pid" 2>/dev/null; then
            break
        fi

        sleep 1
    done

    echo "$nombre no respondió. Revisa logs/$nombre.log" >&2
    exit 1
}

if ! command -v curl >/dev/null 2>&1; then
    echo "Falta curl para verificar /salud." >&2
    exit 1
fi

if [[ "$SOLO_ELIXIR" -eq 0 ]]; then
    if ! command -v docker >/dev/null 2>&1; then
        echo "Falta Docker para iniciar MySQL." >&2
        exit 1
    fi

    echo "Iniciando MySQL..."
    docker compose up -d --wait mysql

    INICIAR java java-custodio 8080 java -cp "target/classes:target/dependency/*" com.halley7.Servidor
    INICIAR haskell haskell-integrador 8081 stack run

    if [[ -f "$RAIZ/prolog-razonador/servidor.pl" ]]; then
        if command -v swipl >/dev/null 2>&1; then
            INICIAR prolog prolog-razonador 8082 swipl -q -l servidor.pl -g "http_server(http_dispatch,[port(8082)]),thread_get_message(_)"
        else
            echo "Aviso: falta SWI-Prolog (swipl); /consultas responderá 503." >&2
        fi
    else
        echo "Aviso: no existe prolog-razonador/servidor.pl; /consultas responderá 503." >&2
    fi
fi

INICIAR elixir elixir-estacion 8083 mix run --no-halt

if [[ "$SOLO_ELIXIR" -eq 0 ]]; then
    requeridos=(tarjetas.csv presencia.csv temperatura.csv energia.json radio.txt bitacora.txt personal.csv estacion.csv)
    vacios=()

    for archivo in "${requeridos[@]}"; do
        if [[ ! -s "$RAIZ/datos/$archivo" ]]; then
            vacios+=("$archivo")
        fi
    done

    if [[ ${#vacios[@]} -gt 0 ]]; then
        echo "Aviso: carga inicial omitida; faltan datos: ${vacios[*]}" >&2
    else
        echo "Cargando evidencia inicial..."
        (
            cd "$RAIZ/elixir-estacion"
            mix run --no-start -e 'Application.ensure_all_started(:req); IO.inspect(Halley.Cargador.ejecutar!(~s(../datos)))'
        )
    fi
fi

echo
echo "Servicios activos:"
for puerto in 8080 8081 8082 8083; do
    if SALUD "$puerto"; then
        echo "  http://localhost:$puerto/salud -> ok"
    fi
done

#!/usr/bin/env bash
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$RAIZ"

DETENER_MYSQL=0
if [[ "${1:-}" == "--mysql" ]]; then
    DETENER_MYSQL=1
fi

shopt -s nullglob
archivos=(.run/*.pid trabajo/pids/*.pid)

for archivo in "${archivos[@]}"; do
    texto="$(head -n 1 "$archivo" 2>/dev/null || true)"
    pid="${texto//[^0-9]/}"

    if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
        echo "Deteniendo $(basename "$archivo" .pid) ($pid)..."

        if kill -0 -- "-$pid" 2>/dev/null; then
            kill -TERM -- "-$pid" 2>/dev/null || true
        else
            kill -TERM "$pid" 2>/dev/null || true
        fi

        for _ in $(seq 1 10); do
            kill -0 "$pid" 2>/dev/null || break
            sleep 1
        done

        if kill -0 "$pid" 2>/dev/null; then
            if kill -0 -- "-$pid" 2>/dev/null; then
                kill -KILL -- "-$pid" 2>/dev/null || true
            else
                kill -KILL "$pid" 2>/dev/null || true
            fi
        fi
    fi

    rm -f "$archivo"
done

if [[ "$DETENER_MYSQL" -eq 1 ]] && command -v docker >/dev/null 2>&1; then
    echo "Deteniendo MySQL..."
    docker compose stop mysql
fi

echo "Procesos del proyecto detenidos."

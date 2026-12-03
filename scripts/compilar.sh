#!/usr/bin/env bash
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$RAIZ"

SOLO_ELIXIR=0
if [[ "${1:-}" == "--solo-elixir" ]]; then
    SOLO_ELIXIR=1
fi

requerir() {
    if ! command -v "$1" >/dev/null 2>&1; then
        echo "Falta $1: $2" >&2
        exit 1
    fi
}

if [[ "$SOLO_ELIXIR" -eq 0 ]]; then
    requerir mvn "se necesita Maven para java-custodio."
    requerir stack "se necesita Stack para haskell-integrador."

    echo "Compilando Java..."
    (cd java-custodio && mvn -q package dependency:copy-dependencies)

    echo "Compilando Haskell..."
    (cd haskell-integrador && stack build)
fi

requerir mix "se necesita Elixir/Mix para elixir-estacion."

echo "Compilando Elixir..."
(
    cd elixir-estacion
    mix deps.get
    mix compile --warnings-as-errors
)

echo "Compilación terminada."

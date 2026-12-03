param(
    [switch]$SoloElixir
)

$ErrorActionPreference = "Stop"
$raiz = Split-Path -Parent $PSScriptRoot
Set-Location $raiz

function Requerir($comando, $mensaje) {
    if (-not (Get-Command $comando -ErrorAction SilentlyContinue)) {
        throw $mensaje
    }
}

if (-not $SoloElixir) {
    Requerir "mvn" "Falta Maven para compilar java-custodio."
    Requerir "stack" "Falta Stack para compilar haskell-integrador."

    Write-Host "Compilando Java..."
    Push-Location (Join-Path $raiz "java-custodio")
    try {
        & mvn -q package dependency:copy-dependencies
        if ($LASTEXITCODE -ne 0) { throw "Falló la compilación de Java." }
    }
    finally {
        Pop-Location
    }

    Write-Host "Compilando Haskell..."
    Push-Location (Join-Path $raiz "haskell-integrador")
    try {
        & stack build
        if ($LASTEXITCODE -ne 0) { throw "Falló la compilación de Haskell." }
    }
    finally {
        Pop-Location
    }
}

Requerir "mix" "Falta Elixir/Mix para compilar elixir-estacion."

Write-Host "Compilando Elixir..."
Push-Location (Join-Path $raiz "elixir-estacion")
try {
    & mix deps.get
    if ($LASTEXITCODE -ne 0) { throw "Falló mix deps.get." }

    & mix compile --warnings-as-errors
    if ($LASTEXITCODE -ne 0) { throw "Falló la compilación de Elixir." }
}
finally {
    Pop-Location
}

Write-Host "Compilación terminada."

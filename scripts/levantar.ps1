param(
    [switch]$SoloElixir,
    [switch]$SinCompilar
)

$ErrorActionPreference = "Stop"
$raiz = Split-Path -Parent $PSScriptRoot
Set-Location $raiz

if (Test-Path (Join-Path $raiz ".env")) {
    Get-Content (Join-Path $raiz ".env") | ForEach-Object {
        if ($_ -match '^\s*([^#][^=]*)\s*=\s*(.*)$') {
            Set-Item -Path ("Env:" + $matches[1].Trim()) -Value $matches[2].Trim()
        }
    }
}

if (-not $env:MYSQL_APP_USER) { $env:MYSQL_APP_USER = "custodio" }
if (-not $env:MYSQL_APP_PASSWORD) { $env:MYSQL_APP_PASSWORD = "custodio" }

New-Item -ItemType Directory -Force -Path (Join-Path $raiz "logs"), (Join-Path $raiz ".run"), (Join-Path $raiz "trabajo\pids") | Out-Null

if (-not $SinCompilar) {
    if ($SoloElixir) {
        & (Join-Path $PSScriptRoot "compilar.ps1") -SoloElixir
    }
    else {
        & (Join-Path $PSScriptRoot "compilar.ps1")
    }
}

function Salud($puerto) {
    try {
        $respuesta = Invoke-WebRequest -Uri "http://127.0.0.1:$puerto/salud" -UseBasicParsing -TimeoutSec 1
        return $respuesta.StatusCode -eq 200
    }
    catch {
        return $false
    }
}

function Iniciar($nombre, $carpeta, $puerto, $ejecutable, $argumentos) {
    if (Salud $puerto) {
        Write-Host "$nombre ya responde en $puerto."
        return
    }

    $log = Join-Path $raiz "logs\$nombre.log"
    $errorLog = Join-Path $raiz "logs\$nombre.err.log"
    $proceso = Start-Process -FilePath $ejecutable -ArgumentList $argumentos -WorkingDirectory (Join-Path $raiz $carpeta) -RedirectStandardOutput $log -RedirectStandardError $errorLog -PassThru -NoNewWindow
    Set-Content -Path (Join-Path $raiz ".run\$nombre.pid") -Value $proceso.Id

    for ($intento = 1; $intento -le 90; $intento++) {
        if (Salud $puerto) {
            Write-Host "$nombre listo en $puerto."
            return
        }

        if ($proceso.HasExited) {
            break
        }

        Start-Sleep -Seconds 1
    }

    throw "$nombre no respondió. Revisa logs/$nombre.log y logs/$nombre.err.log"
}

if (-not $SoloElixir) {
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        throw "Falta Docker para iniciar MySQL."
    }

    Write-Host "Iniciando MySQL..."
    & docker compose up -d --wait mysql
    if ($LASTEXITCODE -ne 0) { throw "No se pudo iniciar MySQL." }

    Iniciar "java" "java-custodio" 8080 "java" @("-cp", "target/classes;target/dependency/*", "com.halley7.Servidor")
    Iniciar "haskell" "haskell-integrador" 8081 "stack" @("run")

    if (Test-Path (Join-Path $raiz "prolog-razonador\servidor.pl")) {
        if (Get-Command swipl -ErrorAction SilentlyContinue) {
            Iniciar "prolog" "prolog-razonador" 8082 "swipl" @("-q", "-l", "servidor.pl", "-g", "http_server(http_dispatch,[port(8082)]),thread_get_message(_)")
        }
        else {
            Write-Warning "Falta SWI-Prolog (swipl); /consultas responderá 503."
        }
    }
    else {
        Write-Warning "No está prolog-razonador/servidor.pl; /consultas responderá 503."
    }
}

Iniciar "elixir" "elixir-estacion" 8083 "cmd.exe" @("/c", "mix", "run", "--no-halt")

if (-not $SoloElixir) {
    $requeridos = @(
        "tarjetas.csv", "presencia.csv", "temperatura.csv", "energia.json",
        "radio.txt", "bitacora.txt", "personal.csv", "estacion.csv"
    )

    $vacios = @()
    foreach ($archivo in $requeridos) {
        $ruta = Join-Path $raiz "datos\$archivo"
        if (-not (Test-Path $ruta) -or (Get-Item $ruta).Length -eq 0) {
            $vacios += $archivo
        }
    }

    if ($vacios.Count -gt 0) {
        Write-Warning ("Carga inicial omitida; faltan datos: " + ($vacios -join ", "))
    }
    else {
        Write-Host "Cargando evidencia inicial..."
        Push-Location (Join-Path $raiz "elixir-estacion")
        try {
            $codigo = "Application.ensure_all_started(:req); IO.inspect(Halley.Cargador.ejecutar!(~s(../datos)))"
            & mix run --no-start -e $codigo
            if ($LASTEXITCODE -ne 0) { throw "Falló la carga inicial." }
        }
        finally {
            Pop-Location
        }
    }
}

Write-Host ""
Write-Host "Servicios activos:"
foreach ($puerto in @(8080, 8081, 8082, 8083)) {
    if (Salud $puerto) {
        Write-Host "  http://localhost:$puerto/salud -> ok"
    }
}

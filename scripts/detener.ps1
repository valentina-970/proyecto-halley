param(
    [switch]$Mysql
)

$ErrorActionPreference = "Stop"
$raiz = Split-Path -Parent $PSScriptRoot
Set-Location $raiz

$archivos = @()

if (Test-Path (Join-Path $raiz ".run")) {
    $archivos += Get-ChildItem (Join-Path $raiz ".run\*.pid") -ErrorAction SilentlyContinue
}

if (Test-Path (Join-Path $raiz "trabajo\pids")) {
    $archivos += Get-ChildItem (Join-Path $raiz "trabajo\pids\*.pid") -ErrorAction SilentlyContinue
}

foreach ($archivo in ($archivos | Sort-Object FullName -Unique)) {
    $texto = Get-Content $archivo.FullName -ErrorAction SilentlyContinue | Select-Object -First 1
    $procesoId = 0

    if ([int]::TryParse($texto, [ref]$procesoId)) {
        $proceso = Get-Process -Id $procesoId -ErrorAction SilentlyContinue

        if ($proceso) {
            Write-Host "Deteniendo $($archivo.BaseName) ($procesoId)..."

            if ($IsWindows -or $env:OS -eq "Windows_NT") {
                & taskkill.exe /PID $procesoId /T /F | Out-Null
            }
            else {
                Stop-Process -Id $procesoId -Force -ErrorAction SilentlyContinue
            }
        }
    }

    Remove-Item $archivo.FullName -Force -ErrorAction SilentlyContinue
}

if ($Mysql -and (Get-Command docker -ErrorAction SilentlyContinue)) {
    Write-Host "Deteniendo MySQL..."
    & docker compose stop mysql
}

Write-Host "Procesos del proyecto detenidos."

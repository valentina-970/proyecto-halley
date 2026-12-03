# Halley-7

Proyecto final de Paradigmas de Programación. Equipo: Isabela (Haskell), Valentina (Prolog y base de datos), Juan Esteban (Java) y Sergio (Elixir).

| Carpeta | Contenido |
| --- | --- |
| `haskell-integrador/` | C1 Integrar la evidencia (puerto 8081) |
| `prolog-razonador/` | C2 Responder a los investigadores (puerto 8082) |
| `java-custodio/` | C5 Custodiar la evidencia y C6 Informe (puerto 8080) |
| `elixir-estacion/` | C3 Recibir en vivo y C4 Atender investigadores (puerto 8083) |
| `db/` | Esquema MySQL 8 y semillas |
| `contrato/` | Contrato de comunicación y ejemplos JSON |
| `bitacora/` | Una entrada por decisión: `AAAA-MM-DD-nombre.md` |
| `informe/` | Informe escrito |
| `scripts/` | Arranque con un comando y pruebas de robustez |
| `datos/` | Los archivos originales de la estación |

## Demo en Docker (recomendada)

Los cinco servicios se ejecutan con Docker Compose, sin instalar los lenguajes en el equipo. Sigue [VIDEO.txt](VIDEO.txt) para la preparación inicial, el arranque, la consulta desde PowerShell y la parada. La demo usa volúmenes propios y solo publica el puerto local 8083.

## Arranque local (sin contenedores de aplicación)

Requisitos: Docker, JDK 17+, Maven, Stack, Elixir 1.15+, curl y, para Prolog, SWI-Prolog 9+.

Los scripts usan `MYSQL_APP_USER=custodio` y `MYSQL_APP_PASSWORD=custodio` por defecto. Si se necesitan otros valores, copiar `.env.example` a `.env` y ajustarlo.

### Linux / macOS

Si los scripts no traen permiso de ejecución:

```bash
chmod +x scripts/*.sh
```

```bash
./scripts/compilar.sh
./scripts/levantar.sh
```

Para levantar solo la estación Elixir:

```bash
./scripts/compilar.sh --solo-elixir
./scripts/levantar.sh --solo-elixir
```

### Windows (PowerShell 7+)

```powershell
.\scripts\compilar.ps1
.\scripts\levantar.ps1
```

Para levantar solo la estación Elixir:

```powershell
.\scripts\compilar.ps1 -SoloElixir
.\scripts\levantar.ps1 -SoloElixir
```

`levantar` inicia MySQL, espera `/salud` de Java, Haskell, Prolog y Elixir, y ejecuta la carga inicial solo si los ocho archivos oficiales de `datos/` existen y no están vacíos. En este clon faltan o están vacíos `tarjetas.csv`, `estacion.csv`, `radio.txt` y `simulacion.txt`, por lo que la carga inicial se omite y se informa la ausencia.

### Simulación y parada

```bash
./scripts/simulador.sh --velocidad 100
./scripts/simulador.sh --intervalo-ms 500 --modo sucio
./scripts/detener.sh
```

```powershell
.\scripts\simulador.ps1 --velocidad 100
.\scripts\simulador.ps1 --intervalo-ms 500 --modo sucio
.\scripts\detener.ps1
```

`detener` no detiene MySQL salvo que se use `--mysql` o `-Mysql`.

## Endpoints de Elixir

- `POST /lectura`: recibe `{fuente, linea}` y responde 202 cuando la lectura quedó sincronizada en el log.
- `POST /consultas`: consulta concurrente con reutilización por pregunta normalizada, versión y modo.
- `POST /correcciones`: reenvía correcciones a Haskell y actualiza la versión.
- `POST /suscripciones`: registra una suscripción por investigador.
- `GET /estado`: recibidas, entregadas, pendientes, versión y procesos de consulta.
- `GET /alertas?investigador=ana`: sondeo dirigido de alertas.
- `GET /alertas/stream?investigador=ana`: SSE de alertas.
- `GET /salud`: estado del servicio.

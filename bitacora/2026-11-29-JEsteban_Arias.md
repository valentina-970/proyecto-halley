## 2026-11-29 — Juan Esteban — Conexión e ingreso de evidencias

Configuré el módulo `java-custodio` con Maven y conecté el servicio Java a MySQL. Elegí serializar las escrituras bloqueando la fila de `cadena_cabeza` con `SELECT ... FOR UPDATE`, para que las escrituras concurrentes respeten el orden de la cadena. Cada evidencia se guarda con su hash y sin modificar las anteriores.

Implementé y probé `POST /evidencia/lectura`. Una lectura válida se guardó correctamente y el reenvío con la misma clave no duplicó la evidencia.

## 2026-12-01 — Juan Esteban — Lotes, correcciones y snapshots

Implementé `POST /evidencia/lote`, la idempotencia de lotes y el registro de correcciones como filas nuevas en la cadena. La corrección de prueba fue `co-0001`; la versión pasó a `5-1`. También ajusté `GET /cadena/verificar` para recorrer evidencias y correcciones.

Pruebas: el lote de ejemplo insertó 3 registros; al repetirlo insertó 0. La cadena respondió `integridad: correcta` con 5 filas antes de la corrección y con 6 después. El snapshot original de la versión 6 respondió `200 OK`. Las rutas rechazaron JSON mal formado con `400` y método incorrecto con `405`.

El snapshot corregido intentó conectarse al integrador Haskell en `8081`, pero la conexión fue rechazada porque el servicio no estaba activo.

## 2026-12-02 — Juan Esteban — Informe, consultas y cliente

Implementé el informe HTML de cinco secciones, `GET /estado`, el guardado y recuperación de consultas y el cliente de consola básico.

Pruebas: el informe respondió `200 OK`; `/estado` devolvió versión `5-1`, 5 evidencias y 1 corrección. La consulta `q-5db042ae93664a33b9` se guardó y se recuperó con su pregunta, respuesta y hash. Desde el cliente, los comandos `verificar` e `informe` respondieron `200`; la cadena estaba correcta con 6 filas.

La reconstrucción de consulta respondió `503` porque el razonador requerido no estaba disponible. Quedó pendiente probarla con Prolog activo, además de probar con Elixir los comandos `linea`, `preguntar`, `suscribir`, `corregir` y `alertas`.

También detecté que algunos textos con tildes ya estaban mal codificados en las semillas de MySQL; lo informé para coordinar su corrección con quien administra esos datos. Se usó ChatGPT como apoyo para escribir y depurar código; el estudiante integró los cambios y ejecutó las pruebas anteriores.

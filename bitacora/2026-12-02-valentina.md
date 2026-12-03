# 2026-12-02 · Valentina

## Mapa del razonador

Los módulos forman un anillo. Se descartó recorrer sin memoria: ante un destino
aislado la búsqueda podría repetirse. Cada camino recuerda sus módulos visitados;
las aristas se leen en ambos sentidos desde `snapshot.estacion`.
`swipl -q -l prolog-razonador/pruebas_mapa.pl -g run_tests -t halt`: 4/4 pruebas
pasaron en SWI-Prolog 10.0.2, incluida GEN–ALM–EXT por P7 y P8.

## Atribución de una credencial perdida

Se descartó identificar siempre al titular a partir de una lectura. La regla
consulta pérdidas anteriores y busca candidatos con posición independiente en
el origen; sin ese respaldo devuelve desconocido. La consulta de ubicación usa
la última entrada exacta y las salidas que podrían no dejar registro.
`swipl -q -l prolog-razonador/pruebas.pl -g run_tests -t halt`: pasaron 25/25
(4 de mapa, 20 preguntas con datos sintéticos y 1 de HTTP con salud y consulta).

Al integrar `develop` en el PR #11, la suite ampliada pasó 39/39 pruebas
(7 de mapa, 31 de preguntas y 1 de HTTP). El custodio compiló con Java 21.

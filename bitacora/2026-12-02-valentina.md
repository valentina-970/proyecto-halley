# 2026-12-02 · Valentina

## Mapa del razonador

Los módulos forman un anillo. Se descartó recorrer sin memoria: ante un destino
aislado la búsqueda podría repetirse. Cada camino recuerda sus módulos visitados;
las aristas se leen en ambos sentidos desde `snapshot.estacion`.
`swipl -q -l prolog-razonador/pruebas_mapa.pl -g run_tests -t halt`: 4/4 pruebas
pasaron en SWI-Prolog 10.0.2, incluida GEN–ALM–EXT por P7 y P8.

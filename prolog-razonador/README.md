# Razonador · puerto 8082

Desde la raíz: `swipl -q -s prolog-razonador/servidor.pl`. Consultar salud con
`curl http://localhost:8082/salud`. En `POST /consultar`, enviar el objeto JSON
`{"pregunta": ..., "snapshot": ...}` con el **contenido** del snapshot, no su ruta.
El servidor no consulta MySQL ni conserva estado entre peticiones.

Prueba de salida: `swipl -q -l prolog-razonador/pruebas.pl -g run_tests -t halt`.
Los datos de prueba son sintéticos. En `pruebas.pl` cada caso construye la pregunta,
el snapshot y la respuesta esperada; la última prueba usa HTTP en un puerto libre.

| Caso | Resultado esperado y por qué |
|---|---|
| Irene en GEN después de entrar | Confirmado: no tiene salida silenciosa con energía. |
| Lucas sin paso anterior | Desconocido: no hay posición inicial. |
| Irene en ALM con lectores activos | Imposible desde su última posición sin nuevo registro. |
| DOR a COM | Posible tras dos minutos: P1 no tiene lector. |
| GEN a ALM durante corte | Posible; se citan el paso anterior y el corte. |
| Un segundo antes de completar el cruce | ALM todavía es imposible. |
| Entrada posterior al restablecimiento | Confirmado en GEN: un corte anterior no abre puertas ahora. |
| GEN a EXT en cuatro minutos | Posible por P7 y la palanca de P8. |
| Misma ruta en 239 segundos | Imposible: exige dos cruces. |
| DOR a LAB-A sin autorización | Imposible en dos minutos con P2 activa. |
| Hora inválida | Desconocido; no se normaliza silenciosamente. |
| Intervalo invertido | Desconocido; los límites no se intercambian. |
| Tarjeta atribuida dentro del intervalo | Confirmado; el uso no necesita coincidir con un extremo. |
| Misma tarjeta fuera del intervalo | Desconocido; no hay uso que citar. |
| Tarjeta perdida, sin candidato independiente | Desconocido; se citan pérdida y uso. |
| Lectura denegada | Se mantiene la ubicación anterior: no hubo cruce. |
| Dos destinos simultáneos distintos | Posible, con ambos IDs; no se elige un ganador. |
| Lectura con margen parcialmente dentro | Posible, no confirmada en el intervalo. |
| Tarjeta perdida con otra persona en origen | Portadora posible; se citan pérdida, lector y posición independiente. |
| Sensor cuenta dos personas | Identidades desconocidas: un conteo no da nombres. |

# Halley-7 · Secciones 1 a 3

## 1. Qué queremos saber

¿Podía una persona llegar desde generadores (`GEN`) hasta el exterior (`EXT`) en cuatro minutos? Esta pregunta distingue dos cosas: el mapa permite evaluar si el recorrido cabe en el tiempo; para afirmar que alguien lo hizo necesitamos evidencia de esa persona. Usamos este ejemplo de práctica para explicar el razonador, no como conclusión de la investigación oficial.

## 2. Cómo conservamos la evidencia

Una lectura de puerta llega como una línea de texto. Haskell la interpreta y Java guarda en MySQL tanto la línea (`evidencia`) como su interpretación (`evento`); si hay un problema, guarda el motivo (`problema`). El campo `evidencia_id` permite volver del evento a la línea que lo originó. El esquema y el diagrama están en `db/esquema.sql` y `db/README.md`.

Si se descubre que un reloj adelantaba, se añade una `correccion`. La línea original se conserva. La versión indica hasta qué punto de la cadena se está consultando. Así se puede explicar qué información estaba disponible cuando se respondió una pregunta.

## 3. Cómo responde Prolog

Elixir envía la pregunta y un *snapshot*: una copia del mapa, las personas y los eventos de la versión consultada. Prolog trabaja solo con esa copia. Para el ejemplo sigue tres pasos:

1. **Buscar un camino.** `mapa.pl` encuentra `GEN → ALM → EXT`, por P7 y P8. Recuerda los módulos visitados para no dar vueltas en el anillo.
2. **Comprobar si se puede pasar.** En este ejemplo hay una persona con acceso a P7 y P8 se puede abrir con palanca. El modelo del taller estima dos minutos por puerta: dos cruces requieren cuatro minutos.
3. **Elegir qué se puede afirmar.** `preguntas.pl` responde `posible`. Con un segundo menos responde `imposible`. Ninguna de esas respuestas identifica a un viajero. En una consulta de identidad, una lectura atribuida puede respaldar un `confirmado`; si la tarjeta se había perdido y no hay evidencia independiente, el portador queda `desconocido`.

**Demostración.** En la rama `feature/prolog-preguntas`, desde la raíz, ejecutar `swipl -q -l prolog-razonador/pruebas.pl -g run_tests -t halt`. Para explicar el ejemplo, abrir los casos `palanca_hacia_exterior` y `tiempo_insuficiente`. En la prueba local pasaron los 25 casos: 4 de mapa, 20 de preguntas y 1 de HTTP. Se usaron datos de prueba; el ensayo con los cuatro servicios y los originales es una comprobación distinta.

**Uso de IA en estas secciones:** se utilizó asistencia de IA para redactar el texto, implementar reglas y preparar pruebas de Prolog. La ejecución local comprueba los casos descritos; no sustituye la revisión del equipo.

# Halley-7: reconstrucción de evidencia y razonamiento sobre una estación

**Informe técnico del proyecto**

| Campo | Valor |
| --- | --- |
| Proyecto | Halley-7 |
| Curso | Paradigmas de Programación |
| Entrega | Informe técnico y demostración |
| Integrantes | Isabela, Valentina Salazar Cabra, Juan Esteban y Sergio |
| Fecha | 2 de diciembre de 2026 |
| Versión del documento | 1.0 |
| Repositorio | https://github.com/valentina-970/proyecto-halley |

<!-- pagebreak -->

## Resumen

Halley-7 reúne registros de una estación: tarjetas, presencia, temperatura, energía, radio y bitácora. El problema no es solo guardar esos datos, sino poder responder qué ocurrió sin inventar identidades ni borrar los originales. El equipo construyó un flujo con cuatro servicios: Elixir recibe lecturas y las conserva en una cola; Haskell las interpreta; Java las custodia en MySQL; y Prolog razona sobre una copia versionada de la evidencia. El informe explica la arquitectura, las decisiones de diseño, los aportes de cada integrante y las pruebas realizadas. Al cierre, el razonador superó 25 pruebas locales y la recepción de Elixir conservó su cola tras un reinicio. La integración completa con los archivos originales queda como trabajo pendiente y se declara con claridad. La conclusión principal es que un recorrido físicamente posible no identifica por sí solo a una persona: la evidencia debe sostener cada afirmación.

**Palabras clave:** evidencia inmutable, trazabilidad, paradigmas de programación, Prolog, Haskell, Elixir, Java, MySQL, incertidumbre.

## Contenido

1. Introducción
2. Requisitos
3. Arquitectura del sistema
4. Diseño e implementación por componente
5. Aportes individuales y prácticas de trabajo
6. Pruebas y resultados
7. Manual de uso
8. Limitaciones, riesgos y trabajo futuro
9. Conclusiones
10. Declaración de uso de inteligencia artificial
11. Referencias
12. Apéndices

<!-- pagebreak -->

## 1. Introducción

### 1.1 Contexto

Halley-7 es una estación con módulos conectados por puertas. Cada fuente de datos observa una parte distinta de la realidad. Un lector de tarjetas registra una credencial y una puerta; un sensor de presencia cuenta personas; una bitácora contiene frases escritas por una persona; la radio y la energía aportan contexto temporal. Ninguna fuente, por separado, cuenta toda la historia.

El proyecto busca reconstruir esa historia con trazabilidad. Para ello combina cuatro paradigmas: concurrencia y tolerancia a fallos en Elixir, programación funcional y tipos algebraicos en Haskell, orientación a objetos y acceso a datos en Java, y programación lógica en Prolog. MySQL actúa como almacén común.

### 1.2 Problema

Los registros pueden llegar tarde, repetirse, tener campos faltantes o estar afectados por relojes desfasados. Una tarjeta puede perderse y ser usada por otra persona. Un conteo de presencia puede indicar que hay dos personas en un módulo sin decir quiénes son. Si el sistema completa esos vacíos con suposiciones, produce respuestas que parecen firmes pero no se pueden defender.

El problema central es, entonces, **responder preguntas usando la evidencia disponible, indicando qué se puede afirmar y qué no**. La conservación del original es parte de la solución: una corrección debe añadir información, no reescribir lo que ya se registró.

### 1.3 Pregunta de investigación

¿Qué permite afirmar la evidencia de Halley-7 sobre la ubicación y los movimientos de una persona, y qué debe quedar explícitamente como desconocido?

Una pregunta concreta guía la demostración: **¿podía una persona ir de generadores (GEN) al exterior (EXT) en cuatro minutos?** El mapa y el tiempo permiten responder si el recorrido era físicamente posible. Para afirmar que una persona concreta lo hizo hace falta evidencia que la identifique.

### 1.4 Objetivos

**Objetivo general.** Construir un sistema distribuido que conserve la evidencia original, la interprete y responda consultas con explicaciones trazables.

**Objetivos específicos.**

1. Definir un contrato común HTTP/JSON para los cuatro servicios.
2. Recibir lecturas y conservarlas en una cola persistente.
3. Interpretar cada fuente con reglas propias y registrar problemas sin borrar datos.
4. Custodiar la evidencia en MySQL con originales inmutables y versiones.
5. Razonar sobre un snapshot con cuatro tipos de pregunta.
6. Probar las reglas con casos que distingan lo confirmado de lo posible.
7. Documentar el estado real del proyecto, sus límites y el uso de inteligencia artificial.

### 1.5 Alcance

El alcance de esta entrega incluye el contrato, el esquema de base de datos, los módulos de interpretación, la recepción en Elixir, el razonador en Prolog y la documentación. También incluye pruebas locales del razonador y la prueba de persistencia registrada por Sergio.

No incluye una demostración integrada con los cuatro servicios y los archivos originales completos. Al corte revisado, algunos archivos de `datos/` estaban vacíos y varias ramas aún no se habían fusionado en `develop`. El informe distingue esas condiciones de los resultados que sí se comprobaron.

### 1.6 Metodología de trabajo

El equipo trabajó con ramas por funcionalidad y solicitudes de integración (pull requests) hacia `develop`. Cada integrante dejó una bitácora con el problema, las alternativas, la decisión y las pruebas. Los commits se hicieron sin atribución de coautoría a herramientas de inteligencia artificial; el uso de IA se declara en la sección 10.

Las reglas de trabajo fueron: una rama por tema, mensajes de commit en imperativo, revisión antes de integrar y pruebas reproducibles cuando fuera posible. Cuando una rama no estaba fusionada, el informe la identifica por nombre y commit en lugar de presentarla como parte de `develop`.

## 2. Requisitos

### 2.1 Requisitos funcionales

| Código | Requisito | Estado en el corte |
| --- | --- | --- |
| RF-01 | Recibir lecturas por HTTP con fuente y línea | Implementado en Elixir; probado por Sergio |
| RF-02 | Validar e interpretar tarjetas, presencia y temperatura | Módulos en Haskell; servidor completo en rama |
| RF-03 | Conservar la línea original y su interpretación | Esquema y código Java en rama |
| RF-04 | Impedir modificaciones y borrados de evidencia | Disparadores en `db/esquema.sql`; script de prueba incluido |
| RF-05 | Entregar un snapshot por versión y modo de evidencia | Ruta en Java; no ejecutada en esta sesión |
| RF-06 | Responder cuatro tipos de pregunta | Implementado y probado en Prolog |
| RF-07 | Registrar correcciones sin borrar el original | Esquema y ruta en Java; regla de aplicación en Haskell |
| RF-08 | Guardar y reconstruir consultas | Código en Java; no ejecutado en esta sesión |
| RF-09 | Verificar la integridad de la cadena | Código en Java; no ejecutado en esta sesión |
| RF-10 | Generar un informe HTML de la estación | Generador en Java; no ejecutado en esta sesión |
| RF-11 | Exponer `GET /salud` en cada servicio | Presente en Elixir, Haskell y Prolog; Java en rama |
| RF-12 | Soportar reintentos sin duplicar una lectura | Clave de idempotencia en el contrato; diseño en Java |

### 2.2 Requisitos no funcionales

| Código | Requisito | Cómo se aborda |
| --- | --- | --- |
| RNF-01 | Salidas deterministas | Mismos insumos y misma versión producen la misma respuesta; no se usa la hora actual dentro de los datos |
| RNF-02 | Fechas en UTC y textos en UTF-8 | Contrato común y validación estricta en Prolog |
| RNF-03 | Toda llamada externa tiene tiempo límite | 5 segundos en el contrato; 2 segundos en la consulta Prolog |
| RNF-04 | El razonador no responde 500 por una pregunta mal formada | Devuelve `desconocido` con un motivo |
| RNF-05 | Reintentos idempotentes | SHA-256 de `fuente + "\n" + línea` para lecturas en vivo |
| RNF-06 | Cada servicio deja su PID | Archivo en `trabajo/pids/<servicio>.pid` |
| RNF-07 | No se exponen secretos en el repositorio | Credenciales fuera de los archivos versionados |
| RNF-08 | Respuestas explicables | Cada respuesta incluye resultado, evidencia y explicación |
| RNF-09 | Solo el custodio escribe en MySQL | Permisos del usuario `custodio` |
| RNF-10 | Pruebas reproducibles | Comandos documentados y datos de prueba separados |

### 2.3 Restricciones

- Entorno Windows, con MySQL 8, SWI-Prolog 10, Elixir 1.18, Java 21 y GHC/Stack.
- Puertos fijos: Java 8080, Haskell 8081, Prolog 8082, Elixir 8083 y MySQL 3306.
- Los servicios se comunican por HTTP con cuerpos JSON; no hay bus de mensajes externo.
- Los archivos originales pueden estar incompletos; el sistema debe poder trabajar con datos de prueba sin confundirlos con los oficiales.
- La estimación de dos minutos por puerta es un supuesto del taller, no una medición del caso.

## 3. Arquitectura del sistema

### 3.1 Vista general

```text
 Fuentes                 Recepción              Interpretación           Custodia
 tarjetas.csv  ──┐
 presencia.csv ──┼──▶ [Elixir 8083] ──HTTP──▶ [Haskell 8081] ──evento──▶ [Java 8080] ──▶ [MySQL 3306]
 temperatura.csv ┘      cola en disco          valida y parsea           guarda original
 energia.json                                                                  │
 radio.csv                                                                     ▼
 bitacora.txt                                                        [Prolog 8082]
                                                                       responde consultas
```

El flujo tiene dos direcciones. En la **ingesta**, una lectura avanza desde Elixir hasta MySQL. En la **consulta**, Java o Elixir obtienen un snapshot y lo envían a Prolog junto con la pregunta. Prolog no consulta la base directamente: razona sobre la copia que recibe. Esa separación hace que una respuesta se pueda reproducir con la misma versión.

### 3.2 Servicios y responsabilidades

| Servicio | Puerto | Responsabilidad principal | Estado al corte |
| --- | --- | --- | --- |
| Custodio Java | 8080 | Guardar evidencia, versiones, consultas e informe | Código en `feature/java-custodio`; PR #4 abierto |
| Integrador Haskell | 8081 | Interpretar cada fuente y aplicar correcciones | Módulos en `develop`; servidor completo en `feature/haskell-parsers` |
| Razonador Prolog | 8082 | Responder preguntas sobre un snapshot | Ramas locales `feature/prolog-mapa` y `feature/prolog-preguntas` |
| Estación Elixir | 8083 | Recibir lecturas y procesarlas en cola | Recepción en `develop`; procesador en PR #6 |
| MySQL | 3306 | Persistencia, cadena e inmutabilidad | Esquema y semillas en `develop` |

### 3.3 Flujo de una lectura

1. Elixir recibe `{"fuente": "...", "linea": "..."}` por `POST /lectura`.
2. Valida la fuente y calcula una clave SHA-256 con la fuente y la línea.
3. Guarda la lectura en una cola persistente y responde `202` cuando ya está en disco.
4. El procesador toma la primera lectura pendiente y llama a Haskell `POST /validar-lectura`.
5. Haskell devuelve un evento o un problema. No inventa un cruce si la línea está incompleta.
6. El procesador envía el resultado a Java `POST /evidencia/lectura`.
7. Java guarda la línea original, el evento o problema, y avanza la cadena en una transacción.
8. Solo después de una respuesta exitosa, el procesador elimina la lectura de la cola.

La regla de eliminar después de guardar evita perder datos si un servicio se cae. También explica por qué un reintento puede ocurrir: el sistema prefiere repetir una entrega antes que perder una lectura. La clave de idempotencia permite que Java reconozca el reintento.

### 3.4 Flujo de una consulta

1. Un investigador envía una pregunta y el modo de evidencia (`original` o `corregida`).
2. El servicio consultado pide a Java el snapshot de la versión elegida.
3. Java entrega eventos, personal y mapa de esa versión.
4. Prolog recibe `{"pregunta": ..., "snapshot": ...}` en `POST /consultar`.
5. Prolog aplica sus reglas y devuelve `resultado`, `personas`, `evidencia` y `explicacion`.
6. Java guarda la consulta y su respuesta para poder reconstruirla después.

### 3.5 Contrato de comunicación

| Aspecto | Decisión |
| --- | --- |
| Protocolo | HTTP con cuerpos JSON en UTF-8 |
| Horas | UTC con formato `2041-06-14T01:20:33Z` |
| Salud | `GET /salud` responde `{"servicio": "...", "estado": "ok"}` |
| Tiempo límite | 5 segundos entre servicios |
| Idempotencia | SHA-256 de `fuente + "\n" + linea` |
| Evidencia en vivo | `raw-<fuente>-` más los 10 primeros caracteres de la clave |
| Evidencia inicial | Clave `lote:<evidencia_id>` |
| Errores | Un servicio caído produce un error explícito, no una respuesta inventada |

El contrato completo y los ejemplos están en `contrato/README.md` y `contrato/ejemplos/`.

### 3.6 Modelo de datos

| Grupo | Tablas | Propósito |
| --- | --- | --- |
| Mapa y personas | `modulo`, `puerta`, `persona`, `acceso`, `alias_persona` | Representar la estación y quién puede pasar por cada puerta |
| Fuentes | `fuente` | Catálogo de tarjetas, presencia, temperatura, energía, radio y bitácora |
| Evidencia | `evidencia`, `evento`, `problema`, `correccion` | Guardar originales, interpretaciones, problemas y ajustes |
| Cadena | `cadena_cabeza` | Apuntar al último eslabón y detectar alteraciones |
| Consultas | `consulta`, `respuesta` | Conservar preguntas, respuestas y su reconstrucción |
| Alertas | `investigador`, `suscripcion`, `alerta` | Notificar a un investigador sobre sus consultas |

Las tablas de evidencia, eventos, problemas, correcciones, consultas y respuestas son de solo inserción. Los disparadores rechazan `UPDATE` y `DELETE`. El usuario `custodio` puede leer e insertar; solo puede actualizar `cadena_cabeza`. El archivo `db/prueba_inmutable.sql` intenta una modificación y un borrado dentro de una transacción y luego revierte. El script está incluido, pero no se ejecutó en esta sesión.

### 3.7 Decisiones transversales

- **Separar original de interpretación.** El original permite auditar; la interpretación permite consultar. Si el parser mejora, se puede volver a interpretar sin perder la línea.
- **Inmutabilidad con correcciones.** Un reloj desfasado no se corrige reescribiendo la lectura: se añade una corrección y se conserva la versión anterior.
- **Incertidumbre explícita.** Las respuestas usan cuatro estados: confirmado, posible, imposible y desconocido. No se fuerza una respuesta binaria cuando la evidencia no alcanza.
- **Idempotencia.** Reintentar una lectura no debe crear un duplicado. La clave se calcula antes de guardar.
- **Determinismo.** La misma pregunta sobre la misma versión debe producir la misma respuesta. Por eso no se usa la hora actual dentro de los datos.
- **Fallos visibles.** Un servicio caído se informa con un error; no se simula una respuesta.
- **Un paradigma para cada problema.** Elixir para concurrencia y recuperación; Haskell para transformaciones puras y tipos; Java para objetos, transacciones y HTTP; Prolog para reglas y búsqueda; MySQL para persistencia.

## 4. Diseño e implementación por componente

### 4.1 Elixir: recepción y procesamiento

Sergio implementó la estación con un proceso `GenServer` llamado `Halley.Cola`. La cola usa un registro en disco (`disk_log`) para que las lecturas pendientes sobrevivan a un reinicio. Cada lectura recibe una clave SHA-256 calculada con la fuente y la línea. El router expone `GET /salud`, `GET /estado` y `POST /lectura`.

El procesador es otro `GenServer`. Toma la primera lectura pendiente, la envía a Haskell y luego a Java. Si una llamada falla, no elimina la lectura y espera con un retroceso que crece de 100 ms a 5 s. Si ambas responden bien, elimina la lectura de la cola. Esta es una entrega *al menos una vez*: puede repetirse, pero no se pierde.

En el corte, `develop` contiene la recepción y la cola. El procesador está en la rama `feature/elixir-procesador` y en el PR #6. Los endpoints de consultas, correcciones, suscripciones y alertas pertenecen a la responsabilidad de Elixir según la guía, pero no están implementados en el router revisado.

### 4.2 Haskell: interpretación por fuente

Isabela separó la interpretación en módulos: `Tarjetas`, `Presencia`, `Temperatura`, `Radio`, `Energia` y `Bitacora`. También creó `Normalizar`, `Alias`, `Personal`, `Serializar` y `Dominio`. Cada fuente tiene sus propias reglas; no se aplica el mismo parser a una fila de tarjeta y a un mensaje de radio.

El estilo funcional ayuda a que cada parser sea una función de entrada a salida, con `Either` para representar un problema. Los alias y las menciones pueden tener más de un candidato; el sistema conserva esa ambigüedad en lugar de elegir un nombre al azar. La rama `feature/haskell-parsers` contiene el servidor Scotty con `/salud`, `/integrar`, `/validar-lectura` y `/aplicar-correcciones`, además del registro del PID. En `develop`, `Main.hs` aún es un esqueleto; la implementación completa está en la rama.

No se registró una ejecución de las pruebas de Haskell en esta sesión. Por eso el informe presenta los módulos como código revisado, no como funcionalidad verificada de extremo a extremo.

### 4.3 Java y MySQL: custodia y versiones

Juan Esteban implementó el servidor del custodio con `HttpServer` en el puerto 8080. Las clases principales son `Servidor`, `CustodiaMySql`, `RepositorioEvidencia`, `ConexionMySql`, `LecturaEntrada`, `GeneradorInforme` y `ClienteConsola`. El servidor expone rutas para salud, verificación de cadena, recepción de lectura, recepción de lote, correcciones, snapshot, informe, estado y consultas.

La custodia sigue una idea simple: cada lectura tiene un original, una interpretación y una posición en la cadena. La transacción guarda el original y el evento o problema; si algo falla, no se avanza la versión. La clave de idempotencia permite que un reintento devuelva la misma versión con `"nueva": false`.

El generador de informe HTML organiza cinco secciones: portada, línea de tiempo, problemas de las fuentes, preguntas con respuestas y apéndice de correcciones. Ese informe describe los registros de la estación; este documento describe el proyecto del equipo.

La rama `feature/java-custodio` contiene el código y el PR #4 está abierto. No se ejecutó el servidor ni se comprobó la reconstrucción de una consulta en esta sesión.

### 4.4 Prolog: mapa y preguntas

Valentina representó el mapa con hechos de conexión. Cada puerta une dos módulos y se puede recorrer en ambos sentidos. La búsqueda de caminos recuerda los módulos visitados; sin esa memoria, el anillo de la estación podría producir ciclos infinitos.

El módulo `mapa.pl` expone `conexion/4`, `camino/5` y `segundos_por_puerta/1`. La estimación es de 120 segundos por puerta, un supuesto del taller. El módulo `preguntas.pl` implementa cuatro tipos:

| Pregunta | Qué responde | Regla principal |
| --- | --- | --- |
| `quien_en_modulo` | Quiénes podían estar en un módulo en un instante | Última entrada exacta y salidas silenciosas posibles |
| `donde_persona` | Dónde podía estar una persona | Última entrada exacta y rutas sin lector |
| `recorrido_posible` | Si una ruta cabe en el tiempo | Camino más corto, accesos y tiempo disponible |
| `quien_uso_tarjeta` | Quién pudo usar una tarjeta | Uso de la credencial separado de la identidad |

Las respuestas usan cuatro estados. `confirmado` significa que la evidencia identificada respalda la afirmación. `posible` significa que hay compatibilidad, pero no una identificación única. `imposible` significa que el tiempo o los accesos excluyen la respuesta. `desconocido` significa que falta evidencia suficiente.

Una decisión importante es la tarjeta perdida. Si una tarjeta se perdió y no hay evidencia independiente, una lectura no identifica al titular: se responde `desconocido` y se citan la pérdida y el uso. Si otra persona estaba en el origen, puede aparecer como portadora posible, pero no como titular confirmada.

El servidor `servidor.pl` escucha en 8082, expone `/salud` y `/consultar`, limita la consulta a 2 segundos y devuelve 400 o 503 con un mensaje cuando la entrada o el razonador fallan. También escribe su PID.

### 4.5 Integración

La integración se apoya en el contrato y en la versión. Una consulta no lee “lo último que haya”: lee un snapshot de una versión concreta. Una corrección se guarda como un registro nuevo; la versión corregida se puede comparar con la original. Esa es la base para reconstruir una respuesta y comprobar si cambió.

Al corte, la integración completa no está cerrada. La tabla de la sección 6.5 muestra qué tramo está verificado y cuál solo está implementado en una rama.

## 5. Aportes individuales y prácticas de trabajo

### 5.1 Isabela: integración funcional en Haskell

Isabela desarrolló los módulos de interpretación por fuente y el servidor HTTP del integrador. Su aporte principal es separar las reglas de cada archivo y conservar la ambigüedad cuando un alias o una mención no identifican a una sola persona. También trabajó en la normalización y en la aplicación de correcciones de reloj. Su trabajo está en `haskell-integrador/` y en la rama `feature/haskell-parsers` (commit 4944668).

### 5.2 Valentina: contrato, MySQL, Prolog y coordinación

Valentina organizó el contrato común y el esquema de custodia. Separó la evidencia original, los eventos, los problemas, las correcciones y las consultas; añadió disparadores de inmutabilidad y permisos para el custodio. En Prolog implementó el mapa, las cuatro preguntas, el servidor HTTP y 25 pruebas locales. También consolidó los aportes del equipo y redactó este informe. Sus ramas locales son `feature/prolog-mapa` (89a7a50), `feature/prolog-preguntas` (a674902) y `feature/informe`.

### 5.3 Juan Esteban: custodio y cliente en Java

Juan Esteban desarrolló el servidor del custodio, el acceso a MySQL, la recepción de lecturas y lotes, las consultas, la reconstrucción y el generador de informe HTML. También creó un cliente de consola para interactuar con la estación y el custodio. Su aporte principal es mantener la transacción entre el original, la interpretación y la versión. Su trabajo está en `java-custodio/` y en la rama `feature/java-custodio` (commit 2966999), con el PR #4 abierto.

### 5.4 Sergio: recepción y procesamiento en Elixir

Sergio desarrolló la recepción HTTP, la cola persistente con `GenServer` y `disk_log`, y el procesador que envía lecturas a Haskell y Java. Su aporte principal es no confirmar una lectura sin haberla guardado y no eliminarla de la cola hasta que el siguiente servicio la acepte. Su trabajo está en `elixir-estacion/`, en `develop` para la recepción (PR #5) y en `feature/elixir-procesador` (PR #6) para el procesador.

### 5.5 Matriz de contribuciones

| Integrante | Componente | Artefactos principales | Verificación en esta entrega |
| --- | --- | --- | --- |
| Isabela | Haskell | `haskell-integrador/src/`, PR #3 y rama 4944668 | Revisión de código; sin ejecución registrada |
| Valentina | Contrato, MySQL, Prolog, informe | `contrato/`, `db/`, `prolog-razonador/`, `informe/` | 25/25 pruebas de Prolog; esquema revisado |
| Juan Esteban | Java y MySQL | `java-custodio/`, PR #4 | Revisión de código; sin ejecución registrada |
| Sergio | Elixir | `elixir-estacion/`, PR #5 y PR #6 | 6/6 pruebas según su bitácora; persistencia comprobada |

### 5.6 Prácticas comunes

- Una rama por funcionalidad y un pull request hacia `develop`.
- Bitácora por integrante con problema, alternativas, decisión, archivos y pruebas.
- Commits en imperativo, sin atribución de coautoría a herramientas de IA.
- Separación entre datos de prueba y datos originales.
- Documentación de lo que no se pudo verificar, en lugar de presentarlo como terminado.

## 6. Pruebas y resultados

### 6.1 Estrategia

Se distinguen tres niveles. Las **pruebas unitarias** comprueban una regla o un parser. Las **pruebas de integración** comprueban que dos servicios se entiendan por HTTP. Las **pruebas de aceptación** comprueban el flujo completo con los archivos originales. Una prueba cuenta como evidencia solo si existe un comando, una salida o una bitácora que la respalde.

### 6.2 Pruebas de Prolog

Se ejecutó el comando `swipl -q -l prolog-razonador/pruebas.pl -g run_tests -t halt` con SWI-Prolog 10.0.2. El resultado fue **25 de 25 pruebas aprobadas**.

| Grupo | Casos | Qué comprueba |
| --- | --- | --- |
| Mapa | 4 | Ruta GEN–ALM–EXT, anillo, sentido inverso y destino aislado |
| Preguntas | 20 | Ubicación, salida sin lector, corte de energía, tiempo, accesos, hora inválida, intervalo invertido, tarjeta perdida, lectura denegada, destinos contradictorios, margen y conteo |
| HTTP | 1 | Salud y consulta por JSON en un puerto libre |

Dos casos resumen la idea central. `palanca_hacia_exterior` obtiene `posible` para GEN → ALM → EXT en cuatro minutos. `tiempo_insuficiente` obtiene `imposible` para la misma ruta en tres minutos y 59 segundos. En ninguno de los dos se identifica a un viajero.

### 6.3 Pruebas de Elixir

La bitácora de Sergio reporta **6 pruebas automatizadas exitosas**. En la prueba de persistencia registró seis lecturas recibidas, seis pendientes y cero entregadas antes de reiniciar el servicio; después del reinicio obtuvo los mismos conteos. Esa observación respalda la recuperación de la cola.

La misma bitácora deja pendiente comprobar la entrega real a Haskell y Java. Recibir una lectura no es lo mismo que custodiarla: la primera solo demuestra que está en la cola.

### 6.4 Haskell y Java

En esta sesión se revisó el código de ambas ramas, pero no se ejecutaron sus pruebas ni sus servidores. Por eso no se afirma que el parser oficial haya procesado el lote completo ni que Java haya reconstruido una consulta. El informe los presenta como implementación disponible para integración.

### 6.5 Matriz de integración

| Tramo | Estado | Evidencia |
| --- | --- | --- |
| Elixir recibe y guarda en disco | Verificado | Bitácora de Sergio; 6/6 pruebas |
| Elixir envía a Haskell | Implementado en rama | `procesador.ex` y `remoto.ex`; sin ejecución conjunta |
| Haskell interpreta | Módulos en rama | Revisión de código; sin ejecución registrada |
| Haskell envía a Java | No verificado | Ruta de procesador; depende de los dos servicios |
| Java guarda en MySQL | Implementado en rama | `CustodiaMySql` y `RepositorioEvidencia`; sin ejecución |
| Java consulta a Prolog | Implementado en rama | Rutas de consulta; sin ejecución |
| Prolog razona | Verificado con datos de prueba | 25/25 pruebas locales |
| Flujo completo con originales | Pendiente | Archivos de `datos/` incompletos |

### 6.6 Ejemplo para la sustentación

1. Abrir `prolog-razonador/pruebas.pl` y ubicar `palanca_hacia_exterior`.
2. Explicar el mapa: GEN → ALM → EXT usa P7 y P8. Son dos cruces.
3. Aplicar el supuesto de dos minutos por puerta: dos cruces requieren cuatro minutos.
4. Mostrar que con cuatro minutos el resultado es `posible` y con 3:59 es `imposible`.
5. Cerrar con la distinción: el mapa dice si el recorrido cabía; no dice quién lo hizo.
6. Si se pregunta por una tarjeta perdida, mostrar que sin evidencia independiente la respuesta es `desconocido`.

### 6.7 Amenazas a la validez

- Los datos de las pruebas de Prolog son sintéticos; no son los archivos originales.
- La estimación de dos minutos por puerta es un supuesto del taller.
- Las ramas de Haskell y Java no se ejecutaron en esta sesión.
- Los archivos `estacion.csv`, `tarjetas.csv` y `radio.txt` estaban vacíos en el corte revisado.
- El uso de IA puede introducir errores; por eso se exige revisión humana y ejecución de pruebas.

## 7. Manual de uso

### 7.1 Requisitos previos

| Herramienta | Versión usada o esperada | Uso |
| --- | --- | --- |
| MySQL | 8 | Esquema, semillas y custodia |
| SWI-Prolog | 10.0.2 | Razonador |
| Elixir y Erlang | 1.18 | Estación |
| Java y Maven | 21 | Custodio |
| GHC y Stack | Según `stack.yaml` | Integrador |

### 7.2 Orden de arranque

1. Crear la base y cargar el esquema.
2. Iniciar Haskell en 8081.
3. Iniciar Java en 8080.
4. Iniciar Prolog en 8082.
5. Iniciar Elixir en 8083.

El orden no es obligatorio para compilar, pero sí para que el procesador encuentre a sus vecinos.

### 7.3 Base de datos

```bash
mysql -u root -p < db/esquema.sql
mysql -u root -p halley7 < db/semillas.sql
mysql -u root -p < db/usuarios.sql
```

Para revisar la inmutabilidad, ejecutar `db/prueba_inmutable.sql` con un usuario que pueda intentar la modificación. El script revierte los cambios al final.

### 7.4 Servicios

**Haskell** (rama `feature/haskell-parsers`):

```bash
cd haskell-integrador
stack build
stack run
```

**Java** (rama `feature/java-custodio`):

```bash
cd java-custodio
mvn -q compile
mvn -q exec:java -Dexec.mainClass=com.halley7.Servidor
```

Si Maven no tiene el plugin de ejecución, abrir el proyecto en un IDE y ejecutar `com.halley7.Servidor` con las dependencias del `pom.xml`.

**Prolog** (desde la raíz, rama `feature/prolog-preguntas`):

```bash
swipl -q -s prolog-razonador/servidor.pl
```

**Elixir**:

```bash
cd elixir-estacion
mix deps.get
mix run --no-halt
```

### 7.5 Comprobaciones de salud

```bash
curl http://localhost:8080/salud
curl http://localhost:8081/salud
curl http://localhost:8082/salud
curl http://localhost:8083/salud
```

Cada uno debe responder con el nombre del servicio y `"estado": "ok"`.

### 7.6 Consulta de ejemplo en Prolog

```bash
curl -X POST http://localhost:8082/consultar \
  -H "Content-Type: application/json" \
  -d @consulta.json
```

El archivo `consulta.json` debe contener la pregunta y el snapshot, no la ruta del snapshot:

```json
{
  "pregunta": {
    "tipo": "recorrido_posible",
    "origen": "GEN",
    "destino": "EXT",
    "desde": "2041-06-14T01:20:00Z",
    "hasta": "2041-06-14T01:24:00Z"
  },
  "snapshot": {
    "id": "v58-original",
    "version": 58,
    "evidencia": "original",
    "eventos": [],
    "personal": [],
    "estacion": []
  }
}
```

Con un snapshot vacío la respuesta será `desconocido` o `imposible`, según el mapa. Para la demostración se usa el snapshot sintético de `pruebas.pl`.

### 7.7 Pruebas y apagado

```bash
swipl -q -l prolog-razonador/pruebas.pl -g run_tests -t halt
```

Cada servicio escribe su PID en `trabajo/pids/`. Para detenerlo, leer el archivo y terminar ese proceso. No se debe detener un servicio desde otro sin revisar el PID, porque se podría cerrar el proceso equivocado.

## 8. Limitaciones, riesgos y trabajo futuro

### 8.1 Limitaciones

- La integración completa no se ejecutó con los cuatro servicios.
- Las ramas de Haskell y Java no están fusionadas en `develop` al corte.
- El procesador de Elixir está en un PR abierto.
- Las ramas de Prolog son locales y aún no se publicaron.
- Los archivos originales de tarjetas, estación y radio estaban vacíos.
- La estimación de tiempo por puerta es un supuesto, no una medición.
- El esquema tiene el script de inmutabilidad, pero no se ejecutó en esta sesión.

### 8.2 Riesgos

| Riesgo | Impacto | Mitigación |
| --- | --- | --- |
| Fusionar ramas con conflictos | Retraso de la entrega | Integrar en orden: contrato, base, Haskell, Java, Elixir, Prolog |
| Confundir una tarjeta perdida con su titular | Acusación falsa | Exigir evidencia independiente; responder `desconocido` si no existe |
| Perder lecturas si un servicio se cae | Evidencia incompleta | Cola persistente y eliminación solo después de guardar |
| Duplicar una lectura en un reintento | Versiones inconsistentes | Clave de idempotencia y respuesta con `"nueva": false` |
| Usar la hora actual en una respuesta | Resultado no reproducible | Snapshot versionado y datos deterministas |
| Permisos demasiado amplios en MySQL | Alteración de evidencia | Usuario `custodio` limitado y disparadores |
| Depender de una IA sin revisar | Errores difíciles de sustentar | Revisión humana, pruebas y declaración de uso |

### 8.3 Trabajo futuro

1. Publicar y revisar primero `feature/prolog-mapa`; después `feature/prolog-preguntas`.
2. Fusionar el PR #4 de Java y el PR #6 de Elixir después de sus pruebas.
3. Cargar los archivos originales y repetir la ingesta completa.
4. Ejecutar una prueba de extremo a extremo con los cuatro servicios.
5. Completar los endpoints de consultas, correcciones, suscripciones y alertas en Elixir.
6. Verificar la reconstrucción de una consulta después de una corrección.
7. Ejecutar el script de inmutabilidad y documentar su salida.
8. Añadir pruebas de caída y recuperación de cada servicio.

## 9. Conclusiones

- Halley-7 separa el original de su interpretación. Esa separación permite auditar una respuesta y volver a interpretar sin borrar evidencia.
- El razonador no convierte una posibilidad física en una identidad. Distingue confirmado, posible, imposible y desconocido, y cita la evidencia que respalda cada respuesta.
- El ejemplo GEN → ALM → EXT muestra la diferencia central: con el supuesto de dos minutos por puerta, cuatro minutos alcanzan para dos cruces; 3:59 no. Eso no prueba que alguien haya hecho el recorrido.
- La recepción de Elixir conserva la cola tras un reinicio, según la prueba registrada por Sergio. La entrega a los demás servicios sigue pendiente de verificación.
- El proyecto tiene una base sólida y honesta: 25 pruebas locales del razonador, un esquema inmutable y un contrato común. La integración completa es el siguiente paso, no un resultado que se pueda dar por hecho.

## 10. Declaración de uso de inteligencia artificial

### 10.1 Alcance y herramientas

El equipo estima que utilizó asistencia de inteligencia artificial en aproximadamente el **60 % del trabajo del proyecto**. Es una estimación colectiva, no un conteo de líneas de código ni una cuota por integrante.

| Herramienta | Proveedor | Uso reportado |
| --- | --- | --- |
| Claude | Anthropic [5] | Apoyo en código y documentación |
| ChatGPT (acceso gratuito y Plus) | OpenAI [6] | Apoyo en código, explicaciones y redacción |
| OpenCode con el modelo deepseek-v4.1-flash-free | OpenCode [7] | Reglas de Prolog, casos de prueba y redacción del informe de Valentina |

### 10.2 Qué se hizo con IA y qué se verificó

La IA se usó para proponer código, generar casos de prueba, explicar errores y mejorar la redacción. Las decisiones de diseño, la revisión del código, la ejecución de las pruebas y la responsabilidad sobre el resultado son del equipo. Los conteos de la sección 6 proceden de ejecuciones y bitácoras, no de respuestas de una IA.

Los commits del proyecto no incluyen atribución de coautoría a herramientas de IA. Esta declaración cumple la función de transparencia y permite rastrear qué partes recibieron asistencia.

### 10.3 Limitaciones de la declaración

El porcentaje es una estimación. No se registró el tiempo exacto de cada sesión ni se separó por archivo. Si el curso exige un desglose más fino, el equipo puede reconstruirlo a partir de las bitácoras y del historial de commits.

## 11. Referencias

[1] Equipo Halley-7 (2026, 26 de noviembre). *Halley-7: Guía general de implementación e integración*. Documento del proyecto, fichas de integrantes (pp. 6–9) y pruebas de integración (p. 10).

[2] Equipo Halley-7 (2026). *Repositorio del proyecto Halley-7*. https://github.com/valentina-970/proyecto-halley . Corte revisado: `develop` d07ec4f; Haskell 4944668; Java 2966999. Véanse `contrato/README.md`, `db/esquema.sql`, `haskell-integrador/src/` y `java-custodio/src/` en sus ramas respectivas.

[3] Valentina (2026, 2 de diciembre). *Mapa, reglas y pruebas del razonador*. Commits locales 89a7a50 y a674902; `prolog-razonador/pruebas.pl` y `bitacora/2026-12-02-valentina.md`.

[4] Sergio (2026). *Bitácora de recepción y procesamiento*. Repositorio del equipo, `bitacora/2026-12-01-sergio.md`; commits ef56de1 (reinicio) y a7ba4c4 (rama del procesador).

[5] Anthropic (s. f.). *Claude* [asistente de inteligencia artificial]. https://claude.ai/

[6] OpenAI (s. f.). *ChatGPT* [asistente de inteligencia artificial; acceso gratuito y plan Plus]. https://chatgpt.com/

[7] OpenCode (2026). *Asistente de programación con el modelo deepseek-v4.1-flash-free* [software]. Sesión de trabajo del proyecto Halley-7.

[8] SWI-Prolog (2026). *SWI-Prolog documentation*. https://www.swi-prolog.org/

[9] Elixir (2026). *GenServer and disk_log documentation*. https://hexdocs.pm/

## 12. Apéndices

### Apéndice A. Evidencia y reproducibilidad

| Evidencia | Comando o archivo | Resultado |
| --- | --- | --- |
| Pruebas de Prolog | `swipl -q -l prolog-razonador/pruebas.pl -g run_tests -t halt` | 25/25 aprobadas |
| Pruebas de Elixir | Bitácora de Sergio | 6/6 aprobadas según registro |
| Persistencia de Elixir | Bitácora de Sergio | 6 recibidas, 6 pendientes, 0 entregadas antes y después del reinicio |
| Inmutabilidad de MySQL | `db/prueba_inmutable.sql` | Script incluido; no ejecutado en esta sesión |
| Mapa de Prolog | `prolog-razonador/mapa.pl` | Ruta GEN–ALM–EXT por P7 y P8 |
| Preguntas de Prolog | `prolog-razonador/preguntas.pl` | Cuatro tipos y cuatro estados |

### Apéndice B. Glosario

- **Evidencia:** línea original tal como llegó, sin interpretación.
- **Evento:** interpretación de una evidencia; por ejemplo, un paso de puerta.
- **Problema:** descripción de una línea que no se pudo interpretar.
- **Snapshot:** copia de eventos, personal y mapa para una versión concreta.
- **Versión:** número que identifica el estado de la cadena en un momento.
- **Corrección:** ajuste registrado como dato nuevo; no borra el original.
- **Idempotencia:** propiedad por la que repetir una operación no cambia el resultado.
- **Salida silenciosa:** cruce por una puerta que no deja registro, como una puerta sin lector o una palanca.
- **Confirmado:** la evidencia identificada respalda la afirmación.
- **Posible:** hay compatibilidad, pero no identificación única.
- **Imposible:** el tiempo o los accesos excluyen la afirmación.
- **Desconocido:** falta evidencia suficiente.

### Apéndice C. Lista de verificación de la entrega

- [x] Contrato HTTP/JSON documentado.
- [x] Esquema de MySQL con inmutabilidad.
- [x] Mapa y preguntas de Prolog.
- [x] 25 pruebas locales de Prolog.
- [x] Informe con aportes por integrante.
- [x] Declaración de uso de IA con referencias.
- [ ] Fusionar los PR pendientes.
- [ ] Cargar los archivos originales.
- [ ] Ejecutar la prueba de extremo a extremo.
- [ ] Revisar el PDF final antes de entregar.

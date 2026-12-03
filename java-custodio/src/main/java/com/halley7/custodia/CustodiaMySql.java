package com.halley7.custodia;

import java.util.UUID;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import com.halley7.dominio.LecturaEntrada;
import com.halley7.infraestructura.ConexionMySql;

import com.fasterxml.jackson.databind.node.ArrayNode;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.Set;

public final class CustodiaMySql implements RepositorioEvidencia {
    private static final ObjectMapper JSON = new ObjectMapper();

    @Override
    public JsonNode agregar(LecturaEntrada lectura) throws Exception {
        if (lectura == null
                || lectura.clave() == null
                || !lectura.clave().matches("[0-9a-f]{64}")
                || lectura.fuente() == null
                || lectura.linea() == null
                || lectura.evidenciaId() == null) {
            throw new IllegalArgumentException("Lectura inválida");
        }

        JsonNode evento = lectura.evento();
        JsonNode problema = lectura.problema();

        boolean hayEvento = evento != null && evento.isObject();
        boolean hayProblema = problema != null && problema.isObject();

        if (hayEvento == hayProblema) {
            throw new IllegalArgumentException(
                    "La lectura debe contener un evento o un problema"
            );
        }

        try (Connection conexion = ConexionMySql.abrir()) {
            conexion.setAutoCommit(false);

            try {
                long ultimoOrden = numero(
                        conexion,
                        "SELECT ultimo_orden FROM cadena_cabeza "
                                + "WHERE id = 1 FOR UPDATE"
                );

                String hashPrevio = uno(
                        conexion,
                        "SELECT ultimo_hash FROM cadena_cabeza WHERE id = 1"
                );

                int fuenteId = Math.toIntExact(numero(
                        conexion,
                        "SELECT id FROM fuente WHERE nombre = ?",
                        lectura.fuente()
                ));

                try (PreparedStatement consulta = conexion.prepareStatement(
                        "SELECT orden, fuente_id, crudo "
                                + "FROM evidencia WHERE clave = ?")) {
                    consulta.setString(1, lectura.clave());

                    try (ResultSet resultado = consulta.executeQuery()) {
                        if (resultado.next()) {
                            if (resultado.getInt("fuente_id") != fuenteId
                                    || !resultado.getString("crudo")
                                    .equals(lectura.linea())) {
                                throw new IllegalArgumentException(
                                        "La clave ya existe con otro contenido"
                                );
                            }

                            long ordenExistente = resultado.getLong("orden");
                            ObjectNode respuesta = JSON.createObjectNode();
                            respuesta.put("nueva", false);
                            respuesta.put(
                                    "version",
                                    versionEnOrden(conexion, ordenExistente)
                            );
                            respuesta.set(
                                    "afecta",
                                    impactoGuardado(
                                            conexion,
                                            lectura.evidenciaId()
                                    )
                            );

                            conexion.commit();
                            return respuesta;
                        }
                    }
                }

                int ordinal = Math.toIntExact(numero(
                        conexion,
                        "SELECT COALESCE(MAX(ordinal), 0) + 1 "
                                + "FROM evidencia WHERE fuente_id = ?",
                        fuenteId
                ));

                long orden = ultimoOrden + 1;
                String hash = sha256(
                        hashPrevio
                                + lectura.fuente()
                                + ordinal
                                + lectura.linea()
                );

                ejecutar(
                        conexion,
                        "INSERT INTO evidencia "
                                + "(orden, id, fuente_id, ordinal, clave, crudo, "
                                + "hash_previo, hash, recibida_en) "
                                + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, UTC_TIMESTAMP(3))",
                        orden,
                        lectura.evidenciaId(),
                        fuenteId,
                        ordinal,
                        lectura.clave(),
                        lectura.linea(),
                        hashPrevio,
                        hash
                );

                if (hayEvento) {
                    guardarEvento(conexion, lectura.evidenciaId(), evento);
                } else {
                    guardarProblema(conexion, lectura.evidenciaId(), problema);
                }

                ejecutar(
                        conexion,
                        "UPDATE cadena_cabeza "
                                + "SET ultimo_orden = ?, ultimo_hash = ? "
                                + "WHERE id = 1",
                        orden,
                        hash
                );

                ObjectNode respuesta = JSON.createObjectNode();
                respuesta.put("nueva", true);
                respuesta.put("version", versionEnOrden(conexion, orden));
                respuesta.set("afecta", impacto(evento));

                conexion.commit();
                return respuesta;

            } catch (Exception error) {
                conexion.rollback();
                throw error;
            }
        }
    }

    @Override
    public JsonNode agregarLote(JsonNode lote) throws Exception {
        if (lote == null
                || !lote.isObject()
                || !lote.path("crudos").isArray()
                || !lote.path("eventos").isArray()
                || !lote.path("problemas").isArray()) {
            throw new IllegalArgumentException(
                    "El lote debe contener crudos, eventos y problemas como arreglos"
            );
        }

        JsonNode crudos = lote.path("crudos");
        if (crudos.isEmpty()) {
            throw new IllegalArgumentException(
                    "El lote debe contener al menos un crudo"
            );
        }

        Map<String, List<JsonNode>> eventosPorEvidencia =
                indexarPorEvidencia(lote.path("eventos"), "eventos");
        Map<String, List<JsonNode>> problemasPorEvidencia =
                indexarPorEvidencia(lote.path("problemas"), "problemas");

        Set<String> idsDelLote = new HashSet<>();

        for (JsonNode crudo : crudos) {
            String id = crudo.path("id").asText();
            String fuente = crudo.path("fuente").asText();
            String linea = crudo.path("linea").asText();
            int ordinal = crudo.path("ordinal").asInt(-1);

            if (!crudo.isObject()
                    || id.isBlank()
                    || fuente.isBlank()
                    || linea.isBlank()
                    || ordinal < 1) {
                throw new IllegalArgumentException(
                        "Cada crudo debe tener id, fuente, ordinal y linea válidos"
                );
            }

            if (!idsDelLote.add(id)) {
                throw new IllegalArgumentException(
                        "El lote repite el id de evidencia: " + id
                );
            }
        }

        for (String evidenciaId : eventosPorEvidencia.keySet()) {
            if (!idsDelLote.contains(evidenciaId)) {
                throw new IllegalArgumentException(
                        "Un evento referencia un crudo que no está en el lote: "
                                + evidenciaId
                );
            }
        }

        for (String evidenciaId : problemasPorEvidencia.keySet()) {
            if (!idsDelLote.contains(evidenciaId)) {
                throw new IllegalArgumentException(
                        "Un problema referencia un crudo que no está en el lote: "
                                + evidenciaId
                );
            }
        }

        try (Connection conexion = ConexionMySql.abrir()) {
            conexion.setAutoCommit(false);

            try {
                long ordenActual = numero(
                        conexion,
                        "SELECT ultimo_orden FROM cadena_cabeza "
                                + "WHERE id = 1 FOR UPDATE"
                );

                String hashActual = uno(
                        conexion,
                        "SELECT ultimo_hash FROM cadena_cabeza WHERE id = 1"
                );

                int insertadas = 0;

                // Se conserva el orden de los crudos recibido en el lote.
                for (JsonNode crudo : crudos) {
                    String evidenciaId = crudo.path("id").asText();
                    String fuente = crudo.path("fuente").asText();
                    int ordinal = crudo.path("ordinal").asInt();
                    String linea = crudo.path("linea").asText();
                    int fuenteId;

                    try {
                        fuenteId = Math.toIntExact(numero(
                                conexion,
                                "SELECT id FROM fuente WHERE nombre = ?",
                                fuente
                        ));
                    } catch (IllegalStateException error) {
                        throw new IllegalArgumentException(
                                "Fuente no registrada: " + fuente,
                                error
                        );
                    }

                    String clave = "lote:" + evidenciaId;

                    // Un reintento idéntico no duplica la evidencia.
                    try (PreparedStatement consulta =
                                 conexion.prepareStatement(
                                         "SELECT fuente_id, ordinal, clave, crudo "
                                                 + "FROM evidencia WHERE id = ?")) {
                        consulta.setString(1, evidenciaId);

                        try (ResultSet resultado = consulta.executeQuery()) {
                            if (resultado.next()) {
                                boolean coincide =
                                        resultado.getInt("fuente_id") == fuenteId
                                                && resultado.getInt("ordinal") == ordinal
                                                && clave.equals(
                                                resultado.getString("clave")
                                        )
                                                && linea.equals(
                                                resultado.getString("crudo")
                                        );

                                if (!coincide) {
                                    throw new IllegalArgumentException(
                                            "El id de evidencia ya existe "
                                                    + "con otros datos: "
                                                    + evidenciaId
                                    );
                                }

                                continue;
                            }
                        }
                    }

                    long nuevoOrden = ordenActual + 1;
                    String nuevoHash = sha256(
                            hashActual + fuente + ordinal + linea
                    );

                    ejecutar(
                            conexion,
                            "INSERT INTO evidencia "
                                    + "(orden, id, fuente_id, ordinal, clave, crudo, "
                                    + "hash_previo, hash, recibida_en) "
                                    + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, UTC_TIMESTAMP(3))",
                            nuevoOrden,
                            evidenciaId,
                            fuenteId,
                            ordinal,
                            clave,
                            linea,
                            hashActual,
                            nuevoHash
                    );

                    for (JsonNode evento :
                            eventosPorEvidencia.getOrDefault(
                                    evidenciaId, List.of())) {
                        guardarEvento(conexion, evidenciaId, evento);
                    }

                    for (JsonNode problema :
                            problemasPorEvidencia.getOrDefault(
                                    evidenciaId, List.of())) {
                        guardarProblema(conexion, evidenciaId, problema);
                    }

                    ordenActual = nuevoOrden;
                    hashActual = nuevoHash;
                    insertadas++;
                }

                if (insertadas > 0) {
                    ejecutar(
                            conexion,
                            "UPDATE cadena_cabeza "
                                    + "SET ultimo_orden = ?, ultimo_hash = ? "
                                    + "WHERE id = 1",
                            ordenActual,
                            hashActual
                    );
                }

                ObjectNode respuesta = JSON.createObjectNode();
                respuesta.put(
                        "version",
                        versionEnOrden(conexion, ordenActual)
                );
                respuesta.put("insertadas", insertadas);

                conexion.commit();
                return respuesta;

            } catch (Exception error) {
                conexion.rollback();
                throw error;
            }
        }
    }

    private static ObjectNode contenidoCorreccion(
            String id,
            String tipo,
            String fuente,
            int segundos,
            int desdeOrdinal,
            String motivo,
            String investigador
    ) {
        return JSON.createObjectNode()
                .put("id", id)
                .put("tipo", tipo)
                .put("fuente", fuente)
                .put("segundos", segundos)
                .put("desdeOrdinal", desdeOrdinal)
                .put("motivo", motivo)
                .put("investigador", investigador);
    }

    @Override
    public JsonNode agregarCorreccion(JsonNode entrada) throws Exception {
        if (entrada == null || !entrada.isObject()) {
            throw new IllegalArgumentException(
                    "La corrección debe ser un objeto JSON"
            );
        }

        String tipo = entrada.path("tipo").asText();
        String fuente = entrada.path("fuente").asText();
        String motivo = entrada.path("motivo").asText();
        String investigador = entrada.path("investigador").asText();
        JsonNode segundosNodo = entrada.get("segundos");

        if (!"desfase_reloj".equals(tipo)
                || fuente.isBlank()
                || motivo.isBlank()
                || investigador.isBlank()
                || segundosNodo == null
                || !segundosNodo.isIntegralNumber()
                || !segundosNodo.canConvertToInt()) {
            throw new IllegalArgumentException(
                    "La corrección requiere tipo desfase_reloj, fuente, "
                            + "segundos entero, motivo e investigador"
            );
        }

        int segundos = segundosNodo.asInt();
        JsonNode desdeNodo = entrada.has("desdeOrdinal")
                ? entrada.get("desdeOrdinal")
                : entrada.get("desde_ordinal");

        if (desdeNodo != null
                && (!desdeNodo.isIntegralNumber()
                || !desdeNodo.canConvertToInt()
                || desdeNodo.asInt() < 0)) {
            throw new IllegalArgumentException(
                    "desdeOrdinal debe ser un entero no negativo"
            );
        }

        int desdeOrdinal = desdeNodo == null ? 0 : desdeNodo.asInt();

        try (Connection conexion = ConexionMySql.abrir()) {
            conexion.setAutoCommit(false);

            try {
                long ordenAnterior = numero(
                        conexion,
                        "SELECT ultimo_orden FROM cadena_cabeza "
                                + "WHERE id = 1 FOR UPDATE"
                );

                String hashPrevio = uno(
                        conexion,
                        "SELECT ultimo_hash FROM cadena_cabeza WHERE id = 1"
                );

                int fuenteId;
                try {
                    fuenteId = Math.toIntExact(numero(
                            conexion,
                            "SELECT id FROM fuente WHERE nombre = ?",
                            fuente
                    ));
                } catch (IllegalStateException error) {
                    throw new IllegalArgumentException(
                            "Fuente no registrada: " + fuente,
                            error
                    );
                }

                ejecutar(
                        conexion,
                        "INSERT IGNORE INTO investigador (nombre) VALUES (?)",
                        investigador
                );

                long secuencia = numero(
                        conexion,
                        "SELECT COALESCE("
                                + "MAX(CAST(SUBSTRING(id, 4) AS UNSIGNED)), 0"
                                + ") + 1 FROM correccion"
                );
                String id = String.format("co-%04d", secuencia);
                long orden = ordenAnterior + 1;

                String contenido = contenidoCorreccion(
                        id, tipo, fuente, segundos, desdeOrdinal,
                        motivo, investigador
                ).toString();
                String hash = sha256(hashPrevio + contenido);

                ejecutar(
                        conexion,
                        "INSERT INTO correccion "
                                + "(orden, id, tipo, fuente_id, segundos, "
                                + "desde_ordinal, motivo, investigador, creada_en, "
                                + "hash_previo, hash) "
                                + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, UTC_TIMESTAMP(3), ?, ?)",
                        orden,
                        id,
                        tipo,
                        fuenteId,
                        segundos,
                        desdeOrdinal,
                        motivo,
                        investigador,
                        hashPrevio,
                        hash
                );

                ejecutar(
                        conexion,
                        "UPDATE cadena_cabeza "
                                + "SET ultimo_orden = ?, ultimo_hash = ? "
                                + "WHERE id = 1",
                        orden,
                        hash
                );

                ObjectNode respuesta = JSON.createObjectNode();
                respuesta.put("version", versionEnOrden(conexion, orden));
                respuesta.put("correccion_id", id);

                conexion.commit();
                return respuesta;

            } catch (Exception error) {
                conexion.rollback();
                throw error;
            }
        }
    }

    @Override
    public JsonNode guardarConsulta(JsonNode entrada) throws Exception {
        if (entrada == null || !entrada.isObject()) {
            throw new IllegalArgumentException(
                    "La consulta debe ser un objeto JSON"
            );
        }

        String investigador = entrada.path("investigador").asText();
        String modo = entrada.path("evidencia").asText("original");
        JsonNode versionNodo = entrada.get("version");
        JsonNode pregunta = entrada.get("pregunta");
        JsonNode respuesta = entrada.get("respuesta");

        if (investigador.isBlank()
                || versionNodo == null
                || !versionNodo.canConvertToLong()
                || pregunta == null
                || !pregunta.isObject()
                || respuesta == null
                || !respuesta.isObject()
                || (!"original".equals(modo) && !"corregida".equals(modo))) {
            throw new IllegalArgumentException(
                    "Faltan investigador, versión, evidencia, pregunta o respuesta"
            );
        }

        long version = versionNodo.asLong();

        // La pregunta y la respuesta quedan asociadas a esta versión exacta.
        JsonNode snapshot = obtenerSnapshot(version, modo);
        String hashRespuesta = sha256(
                snapshot.toString() + pregunta.toString() + respuesta.toString()
        );

        String id = "q-" + UUID.randomUUID()
                .toString()
                .replace("-", "")
                .substring(0, 18);

        String resultado = respuesta.path("resultado").asText("desconocido");
        JsonNode evidencias = respuesta.path("evidencia");

        if (!evidencias.isArray()) {
            evidencias = JSON.createArrayNode();
        }

        try (Connection conexion = ConexionMySql.abrir()) {
            conexion.setAutoCommit(false);

            try {
                ejecutar(
                        conexion,
                        "INSERT IGNORE INTO investigador (nombre) VALUES (?)",
                        investigador
                );

                ejecutar(
                        conexion,
                        "INSERT INTO consulta "
                                + "(id, investigador, version, modo, pregunta, creada_en) "
                                + "VALUES (?, ?, ?, ?, ?, UTC_TIMESTAMP(3))",
                        id,
                        investigador,
                        version,
                        modo,
                        pregunta.toString()
                );

                ejecutar(
                        conexion,
                        "INSERT INTO respuesta "
                                + "(consulta_id, resultado, json, evidencias, hash) "
                                + "VALUES (?, ?, ?, ?, ?)",
                        id,
                        resultado,
                        respuesta.toString(),
                        evidencias.toString(),
                        hashRespuesta
                );

                conexion.commit();

                return JSON.createObjectNode().put("consulta_id", id);

            } catch (Exception error) {
                conexion.rollback();
                throw error;
            }
        }
    }

    @Override
    public JsonNode reconstruirConsulta(String id) throws Exception {
        JsonNode guardada = obtenerConsulta(id);

        if (guardada == null) {
            throw new IllegalArgumentException("Consulta no encontrada");
        }

        long version = guardada.path("version").asLong();
        String modo = guardada.path("evidencia").asText();
        JsonNode snapshot = obtenerSnapshot(version, modo);

        ObjectNode cuerpo = JSON.createObjectNode();
        cuerpo.set("pregunta", guardada.path("pregunta"));
        cuerpo.set("snapshot", snapshot);

        HttpRequest solicitud = HttpRequest.newBuilder()
                .uri(URI.create(System.getenv().getOrDefault("HALLEY_PROLOG", "http://localhost:8082") + "/consultar"))
                .timeout(Duration.ofSeconds(5))
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(cuerpo.toString()))
                .build();

        HttpClient cliente = HttpClient.newBuilder()
                .connectTimeout(Duration.ofSeconds(3))
                .build();

        HttpResponse<String> respuesta = cliente.send(
                solicitud,
                HttpResponse.BodyHandlers.ofString()
        );

        if (respuesta.statusCode() != 200) {
            throw new IllegalStateException(
                    "El razonador Prolog respondió " + respuesta.statusCode()
            );
        }

        JsonNode reconstruida = JSON.readTree(respuesta.body());
        boolean identica = guardada.path("respuesta").equals(reconstruida);

        return JSON.createObjectNode()
                .put("consulta_id", id)
                .put("reconstruccion", identica ? "IDENTICA" : "DIFERENTE");
    }

    @Override
    public JsonNode obtenerConsulta(String id) throws Exception {
        if (id == null || id.isBlank()) {
            throw new IllegalArgumentException("Falta el id de consulta");
        }

        String sql = """
            SELECT c.id, c.investigador, c.version, c.modo, c.pregunta,
                   c.creada_en, r.resultado, r.json AS respuesta,
                   r.evidencias, r.hash
            FROM consulta c
            JOIN respuesta r ON r.consulta_id = c.id
            WHERE c.id = ?
            """;

        try (Connection conexion = ConexionMySql.abrir();
             PreparedStatement consulta = conexion.prepareStatement(sql)) {
            consulta.setString(1, id);

            try (ResultSet resultado = consulta.executeQuery()) {
                if (!resultado.next()) {
                    return null;
                }

                ObjectNode salida = JSON.createObjectNode();
                salida.put("consulta_id", resultado.getString("id"));
                salida.put("investigador", resultado.getString("investigador"));
                salida.put("version", resultado.getLong("version"));
                salida.put("evidencia", resultado.getString("modo"));
                salida.set(
                        "pregunta",
                        JSON.readTree(resultado.getString("pregunta"))
                );
                salida.put("resultado", resultado.getString("resultado"));
                salida.set(
                        "respuesta",
                        JSON.readTree(resultado.getString("respuesta"))
                );
                salida.set(
                        "evidencias",
                        JSON.readTree(resultado.getString("evidencias"))
                );
                salida.put("hash", resultado.getString("hash"));

                return salida;
            }
        }
    }

    private static Map<String, List<JsonNode>> indexarPorEvidencia(
            JsonNode registros,
            String nombre
    ) {
        Map<String, List<JsonNode>> indice = new HashMap<>();

        for (JsonNode registro : registros) {
            if (!registro.isObject()) {
                throw new IllegalArgumentException(
                        "Cada elemento de " + nombre + " debe ser un objeto"
                );
            }

            String evidenciaId = registro.path("evidencia_id").asText();
            if (evidenciaId.isBlank()) {
                throw new IllegalArgumentException(
                        "Cada elemento de " + nombre
                                + " debe indicar evidencia_id"
                );
            }

            indice.computeIfAbsent(
                    evidenciaId,
                    ignorado -> new ArrayList<>()
            ).add(registro);
        }

        return indice;
    }

    private static void guardarEvento(
            Connection conexion,
            String evidenciaId,
            JsonNode evento
    ) throws Exception {
        String id = evento.path("id").asText();
        String tipo = evento.path("tipo").asText();
        String instante = evento.path("ts").asText();

        if (id.isBlank() || tipo.isBlank() || instante.isBlank()) {
            throw new IllegalArgumentException(
                    "El evento debe tener id, tipo y ts"
            );
        }

        ejecutar(
                conexion,
                "INSERT INTO evento (id, evidencia_id, ts, tipo, json) "
                        + "VALUES (?, ?, ?, ?, ?)",
                id,
                evidenciaId,
                convertirFecha(instante),
                tipo,
                evento.toString()
        );
    }

    private static void guardarProblema(
            Connection conexion,
            String evidenciaId,
            JsonNode problema
    ) throws Exception {
        String id = problema.path("id").asText();
        String tipo = problema.path("tipo").asText();
        String motivo = problema.path("motivo").asText();
        boolean usado = problema.path("usado").asBoolean(false);

        if (id.isBlank() || tipo.isBlank() || motivo.isBlank()) {
            throw new IllegalArgumentException(
                    "El problema debe tener id, tipo y motivo"
            );
        }

        ejecutar(
                conexion,
                "INSERT INTO problema "
                        + "(id, evidencia_id, tipo, motivo, usado) "
                        + "VALUES (?, ?, ?, ?, ?)",
                id,
                evidenciaId,
                tipo,
                motivo,
                usado
        );
    }

    private static Timestamp convertirFecha(String texto) {
        try {
            return Timestamp.from(Instant.parse(texto));
        } catch (DateTimeParseException error) {
            LocalDateTime local = LocalDateTime.parse(texto);
            return Timestamp.from(local.toInstant(ZoneOffset.UTC));
        }
    }

    private static ObjectNode impacto(JsonNode evento) {
        ObjectNode afecta = JSON.createObjectNode();
        var modulos = afecta.putArray("modulos");
        var personas = afecta.putArray("personas");

        if (evento != null && evento.isObject()) {
            JsonNode datos = evento.path("datos");

            for (String campo : new String[]{"desde", "hacia", "modulo"}) {
                if (datos.hasNonNull(campo)) {
                    modulos.add(datos.get(campo));
                }
            }

            JsonNode candidatos = evento.path("persona").path("candidatos");
            if (candidatos.isArray()) {
                candidatos.forEach(personas::add);
            }

            JsonNode instante = evento.path("ts");
            if (instante.isMissingNode() || instante.isNull()) {
                instante = JSON.getNodeFactory().nullNode();
            }

            afecta.set("desde", instante);
            afecta.set("hasta", instante);
        } else {
            afecta.set("desde", JSON.getNodeFactory().nullNode());
            afecta.set("hasta", JSON.getNodeFactory().nullNode());
        }

        return afecta;
    }

    private static JsonNode impactoGuardado(
            Connection conexion,
            String evidenciaId
    ) throws Exception {
        try (PreparedStatement consulta = conexion.prepareStatement(
                "SELECT json FROM evento WHERE evidencia_id = ?")) {
            consulta.setString(1, evidenciaId);

            try (ResultSet resultado = consulta.executeQuery()) {
                if (resultado.next()) {
                    return impacto(
                            JSON.readTree(resultado.getString("json"))
                    );
                }
            }
        }

        return impacto(null);
    }

    @Override
    public JsonNode obtenerSnapshot(long version, String modo) throws Exception {
        if (version < 0) {
            throw new IllegalArgumentException("La versión no puede ser negativa");
        }
        if (!"original".equals(modo) && !"corregida".equals(modo)) {
            throw new IllegalArgumentException(
                    "evidencia debe ser original o corregida"
            );
        }

        try (Connection conexion = ConexionMySql.abrir()) {
            long ultimaVersion = numero(
                    conexion,
                    "SELECT ultimo_orden FROM cadena_cabeza WHERE id = 1"
            );

            if (version > ultimaVersion) {
                throw new IllegalArgumentException(
                        "La versión solicitada no existe"
                );
            }

            ArrayNode eventos = JSON.createArrayNode();

            String sqlEventos = """
                SELECT ev.json
                FROM evento ev
                JOIN evidencia e ON e.id = ev.evidencia_id
                WHERE e.orden <= ?
                ORDER BY e.orden, ev.id
                """;

            try (PreparedStatement consulta =
                         conexion.prepareStatement(sqlEventos)) {
                consulta.setLong(1, version);

                try (ResultSet resultado = consulta.executeQuery()) {
                    while (resultado.next()) {
                        eventos.add(JSON.readTree(resultado.getString("json")));
                    }
                }
            }

            ArrayNode personal = JSON.createArrayNode();
            Map<String, ObjectNode> personasPorTarjeta = new HashMap<>();

            String sqlPersonal = """
                SELECT p.tarjeta, p.nombre, p.cargo, a.puerta
                FROM persona p
                LEFT JOIN acceso a ON a.tarjeta = p.tarjeta
                ORDER BY p.tarjeta, a.puerta
                """;

            try (PreparedStatement consulta =
                         conexion.prepareStatement(sqlPersonal);
                 ResultSet resultado = consulta.executeQuery()) {

                while (resultado.next()) {
                    String tarjeta = resultado.getString("tarjeta");
                    ObjectNode persona = personasPorTarjeta.get(tarjeta);

                    if (persona == null) {
                        persona = JSON.createObjectNode()
                                .put("tarjeta", tarjeta)
                                .put("nombre", resultado.getString("nombre"))
                                .put("cargo", resultado.getString("cargo"));
                        persona.putArray("accesos");
                        personasPorTarjeta.put(tarjeta, persona);
                        personal.add(persona);
                    }

                    String puerta = resultado.getString("puerta");
                    if (puerta != null) {
                        persona.withArray("accesos").add(puerta);
                    }
                }
            }

            ArrayNode estacion = JSON.createArrayNode();

            String sqlEstacion = """
                SELECT codigo, modulo_1, modulo_2, lector
                FROM puerta
                ORDER BY codigo
                """;

            try (PreparedStatement consulta =
                         conexion.prepareStatement(sqlEstacion);
                 ResultSet resultado = consulta.executeQuery()) {

                while (resultado.next()) {
                    estacion.add(JSON.createObjectNode()
                            .put("puerta", resultado.getString("codigo"))
                            .put("modulo_1", resultado.getString("modulo_1"))
                            .put("modulo_2", resultado.getString("modulo_2"))
                            .put("lector", resultado.getBoolean("lector")));
                }
            }

            if ("corregida".equals(modo)) {
                ArrayNode correcciones = JSON.createArrayNode();

                String sqlCorrecciones = """
                    SELECT c.id, c.tipo, f.nombre AS fuente, c.segundos,
                           c.desde_ordinal, c.motivo, c.investigador
                    FROM correccion c
                    JOIN fuente f ON f.id = c.fuente_id
                    WHERE c.orden <= ?
                    ORDER BY c.orden
                    """;

                try (PreparedStatement consulta =
                             conexion.prepareStatement(sqlCorrecciones)) {
                    consulta.setLong(1, version);

                    try (ResultSet resultado = consulta.executeQuery()) {
                        while (resultado.next()) {
                            correcciones.add(JSON.createObjectNode()
                                    .put("id", resultado.getString("id"))
                                    .put("tipo", resultado.getString("tipo"))
                                    .put("fuente", resultado.getString("fuente"))
                                    .put("segundos", resultado.getInt("segundos"))
                                    .put("desdeOrdinal",
                                            resultado.getInt("desde_ordinal"))
                                    .put("motivo", resultado.getString("motivo"))
                                    .put("investigador",
                                            resultado.getString("investigador")));
                        }
                    }
                }

                ObjectNode cuerpo = JSON.createObjectNode();
                cuerpo.set("eventos", eventos);
                cuerpo.set("correcciones", correcciones);

                HttpRequest solicitud = HttpRequest.newBuilder()
                        .uri(URI.create(
                                System.getenv().getOrDefault("HALLEY_HASKELL", "http://localhost:8081") + "/aplicar-correcciones"
                        ))
                        .timeout(Duration.ofSeconds(5))
                        .header("Content-Type", "application/json")
                        .POST(HttpRequest.BodyPublishers.ofString(cuerpo.toString()))
                        .build();

                HttpClient cliente = HttpClient.newBuilder()
                        .connectTimeout(Duration.ofSeconds(3))
                        .build();

                HttpResponse<String> respuesta = cliente.send(
                        solicitud,
                        HttpResponse.BodyHandlers.ofString()
                );

                if (respuesta.statusCode() != 200) {
                    throw new SQLException(
                            "El integrador Haskell respondió "
                                    + respuesta.statusCode()
                    );
                }

                JsonNode eventosCorregidos = JSON.readTree(respuesta.body());

                if (eventosCorregidos.isObject()) {
                    eventosCorregidos = eventosCorregidos.path("eventos");
                }
                if (!eventosCorregidos.isArray()) {
                    throw new IllegalStateException(
                            "Haskell no devolvió una lista de eventos"
                    );
                }

                eventos = (ArrayNode) eventosCorregidos;
            }

            ObjectNode snapshot = JSON.createObjectNode();
            snapshot.put("id", "v" + version + "-" + modo);
            snapshot.put("version", version);
            snapshot.put("evidencia", modo);
            snapshot.set("eventos", eventos);
            snapshot.set("personal", personal);
            snapshot.set("estacion", estacion);

            return snapshot;
        }
    }

    private static String versionEnOrden(
            Connection conexion,
            long orden
    ) throws Exception {
        long evidencias = numero(
                conexion,
                "SELECT COUNT(*) FROM evidencia WHERE orden <= ?",
                orden
        );
        long correcciones = numero(
                conexion,
                "SELECT COUNT(*) FROM correccion WHERE orden <= ?",
                orden
        );

        return evidencias + "-" + correcciones;
    }

    private static String sha256(String texto) throws Exception {
        byte[] bytes = texto.getBytes(StandardCharsets.UTF_8);
        byte[] resumen = MessageDigest.getInstance("SHA-256").digest(bytes);
        return HexFormat.of().formatHex(resumen);
    }

    private static String uno(
            Connection conexion,
            String sql,
            Object... parametros
    ) throws Exception {
        try (PreparedStatement consulta = conexion.prepareStatement(sql)) {
            for (int i = 0; i < parametros.length; i++) {
                consulta.setObject(i + 1, parametros[i]);
            }

            try (ResultSet resultado = consulta.executeQuery()) {
                if (!resultado.next()) {
                    throw new IllegalStateException(
                            "No se encontró un dato requerido"
                    );
                }
                return resultado.getString(1);
            }
        }
    }

    private static long numero(
            Connection conexion,
            String sql,
            Object... parametros
    ) throws Exception {
        return Long.parseLong(uno(conexion, sql, parametros));
    }

    private static void ejecutar(
            Connection conexion,
            String sql,
            Object... parametros
    ) throws Exception {
        try (PreparedStatement consulta = conexion.prepareStatement(sql)) {
            for (int i = 0; i < parametros.length; i++) {
                consulta.setObject(i + 1, parametros[i]);
            }
            consulta.executeUpdate();
        }
    }

    @Override
    public JsonNode estado() throws Exception {
        try (Connection conexion = ConexionMySql.abrir()) {
            long evidencias = numero(
                    conexion,
                    "SELECT COUNT(*) FROM evidencia"
            );
            long correcciones = numero(
                    conexion,
                    "SELECT COUNT(*) FROM correccion"
            );

            return JSON.createObjectNode()
                    .put("version", evidencias + "-" + correcciones)
                    .put("evidencias", evidencias)
                    .put("correcciones", correcciones);
        }
    }

    @Override
    public JsonNode verificarCadena() throws Exception {
        try (Connection conexion = ConexionMySql.abrir()) {
            conexion.setTransactionIsolation(
                    Connection.TRANSACTION_REPEATABLE_READ
            );
            conexion.setAutoCommit(false);

            try {
                String hashAnterior = "0".repeat(64);
                long ultimoOrdenLeido = 0;
                long filas = 0;

                String consultaSql = """
                    SELECT orden, clase, hash_previo, hash, fuente,
                           ordinal, crudo, id_c, tipo_c, segundos,
                           desde_ordinal, motivo, investigador
                    FROM (
                        SELECT e.orden, 'evidencia' AS clase,
                               e.hash_previo, e.hash, f.nombre AS fuente,
                               e.ordinal, e.crudo,
                               NULL AS id_c, NULL AS tipo_c,
                               NULL AS segundos, NULL AS desde_ordinal,
                               NULL AS motivo, NULL AS investigador
                        FROM evidencia e
                        JOIN fuente f ON f.id = e.fuente_id

                        UNION ALL

                        SELECT c.orden, 'correccion' AS clase,
                               c.hash_previo, c.hash, f.nombre AS fuente,
                               NULL AS ordinal, NULL AS crudo,
                               c.id AS id_c, c.tipo AS tipo_c,
                               c.segundos, c.desde_ordinal,
                               c.motivo, c.investigador
                        FROM correccion c
                        JOIN fuente f ON f.id = c.fuente_id
                    ) cadena
                    ORDER BY orden
                    """;

                try (PreparedStatement consulta =
                             conexion.prepareStatement(consultaSql);
                     ResultSet resultado = consulta.executeQuery()) {

                    while (resultado.next()) {
                        long orden = resultado.getLong("orden");
                        String clase = resultado.getString("clase");
                        String previoGuardado =
                                resultado.getString("hash_previo");
                        String hashGuardado = resultado.getString("hash");

                        String contenido;
                        if ("evidencia".equals(clase)) {
                            contenido = resultado.getString("fuente")
                                    + resultado.getLong("ordinal")
                                    + resultado.getString("crudo");
                        } else {
                            contenido = contenidoCorreccion(
                                    resultado.getString("id_c"),
                                    resultado.getString("tipo_c"),
                                    resultado.getString("fuente"),
                                    resultado.getInt("segundos"),
                                    resultado.getInt("desde_ordinal"),
                                    resultado.getString("motivo"),
                                    resultado.getString("investigador")
                            ).toString();
                        }

                        String hashCalculado = sha256(hashAnterior + contenido);

                        if (orden != ultimoOrdenLeido + 1
                                || !hashAnterior.equals(previoGuardado)
                                || !hashCalculado.equals(hashGuardado)) {
                            conexion.rollback();

                            return JSON.createObjectNode()
                                    .put("integridad", "rota")
                                    .put("tabla", clase)
                                    .put("orden", orden);
                        }

                        hashAnterior = hashCalculado;
                        ultimoOrdenLeido = orden;
                        filas++;
                    }
                }

                try (PreparedStatement consulta = conexion.prepareStatement(
                        "SELECT ultimo_orden, ultimo_hash "
                                + "FROM cadena_cabeza WHERE id = 1");
                     ResultSet resultado = consulta.executeQuery()) {

                    if (!resultado.next()) {
                        throw new SQLException(
                                "No existe la cabeza de la cadena"
                        );
                    }

                    long ordenCabeza = resultado.getLong("ultimo_orden");
                    String hashCabeza = resultado.getString("ultimo_hash");

                    if (ordenCabeza != ultimoOrdenLeido
                            || !hashAnterior.equals(hashCabeza)) {
                        conexion.rollback();

                        return JSON.createObjectNode()
                                .put("integridad", "rota")
                                .put("tabla", "cadena_cabeza")
                                .put("orden", ordenCabeza);
                    }
                }

                conexion.commit();

                return JSON.createObjectNode()
                        .put("integridad", "correcta")
                        .put("filas", filas);

            } catch (Exception error) {
                conexion.rollback();
                throw error;
            }
        }
    }
}

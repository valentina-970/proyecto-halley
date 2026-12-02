package com.halley7.custodia;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import com.halley7.dominio.LecturaEntrada;
import com.halley7.infraestructura.ConexionMySql;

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
import java.util.HexFormat;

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
                // Bloquea la cabeza para que dos escrituras no alteren el orden.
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

                // Si la clave ya existe, devolvemos la versión original.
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
                        SELECT e.orden, f.nombre AS fuente, e.ordinal, e.crudo,
                               e.hash_previo, e.hash
                        FROM evidencia e
                        JOIN fuente f ON f.id = e.fuente_id
                        ORDER BY e.orden
                        """;

                try (PreparedStatement consulta =
                             conexion.prepareStatement(consultaSql);
                     ResultSet resultado = consulta.executeQuery()) {

                    while (resultado.next()) {
                        long orden = resultado.getLong("orden");
                        String hashPrevioGuardado =
                                resultado.getString("hash_previo");
                        String hashGuardado = resultado.getString("hash");

                        String hashCalculado = sha256(
                                hashAnterior
                                        + resultado.getString("fuente")
                                        + resultado.getLong("ordinal")
                                        + resultado.getString("crudo")
                        );

                        if (!hashAnterior.equals(hashPrevioGuardado)
                                || !hashCalculado.equals(hashGuardado)) {
                            conexion.rollback();

                            return JSON.createObjectNode()
                                    .put("integridad", "rota")
                                    .put("tabla", "evidencia")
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

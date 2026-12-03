package com.halley7.informe;

import com.fasterxml.jackson.databind.JsonNode;
import com.halley7.custodia.RepositorioEvidencia;
import com.halley7.infraestructura.ConexionMySql;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;

public final class GeneradorInforme {
    private final RepositorioEvidencia repositorio;

    public GeneradorInforme(RepositorioEvidencia repositorio) {
        this.repositorio = repositorio;
    }

    public String generar(String modo) throws Exception {
        JsonNode cadena = repositorio.verificarCadena();
        long version = cadena.path("filas").asLong();
        JsonNode snapshot = repositorio.obtenerSnapshot(version, modo);

        StringBuilder html = new StringBuilder("""
                <!doctype html>
                <html lang="es">
                <head>
                  <meta charset="utf-8">
                  <title>Informe Halley-7</title>
                  <style>
                    body { font-family: sans-serif; max-width: 1000px;
                           margin: 2rem auto; line-height: 1.5; }
                    table { border-collapse: collapse; width: 100%; }
                    th, td { border: 1px solid #aaa; padding: .5rem;
                             text-align: left; vertical-align: top; }
                    pre { white-space: pre-wrap; }
                  </style>
                </head>
                <body>
                <h1>Informe Halley-7</h1>
                """);

        html.append("<section><h2>1. Portada</h2>")
                .append("<p>Versión: ").append(version).append("</p>")
                .append("<p>Evidencia: ").append(escapar(modo)).append("</p>")
                .append("<p>Integridad de cadena: ")
                .append(escapar(cadena.path("integridad").asText("desconocida")))
                .append("</p></section>");

        html.append("<section><h2>2. Línea de tiempo</h2><table>")
                .append("<tr><th>Fecha UTC</th><th>Tipo</th>")
                .append("<th>Evidencia</th><th>Datos</th></tr>");

        for (JsonNode evento : snapshot.path("eventos")) {
            html.append("<tr><td>")
                    .append(escapar(evento.path("ts").asText()))
                    .append("</td><td>")
                    .append(escapar(evento.path("tipo").asText()))
                    .append("</td><td>")
                    .append(escapar(evento.path("evidencia_id").asText()))
                    .append("</td><td><pre>")
                    .append(escapar(evento.path("datos").toString()))
                    .append("</pre></td></tr>");
        }
        html.append("</table></section>");

        html.append("<section><h2>3. Problemas de las fuentes</h2><ul>");
        agregarProblemas(html, version);
        html.append("</ul></section>");

        html.append("<section><h2>4. Preguntas y respuestas</h2><ul>");
        agregarConsultas(html, version);
        html.append("</ul></section>");

        html.append("<section><h2>5. Apéndice de correcciones</h2><ul>");
        agregarCorrecciones(html, version);
        html.append("</ul></section>");

        html.append("</body></html>");
        return html.toString();
    }

    private static void agregarProblemas(StringBuilder html, long version)
            throws Exception {
        String sql = """
                SELECT p.id, p.tipo, p.motivo, p.evidencia_id, e.crudo
                FROM problema p
                JOIN evidencia e ON e.id = p.evidencia_id
                WHERE e.orden <= ?
                ORDER BY e.orden, p.id
                """;

        try (Connection conexion = ConexionMySql.abrir();
             PreparedStatement consulta = conexion.prepareStatement(sql)) {
            consulta.setLong(1, version);

            try (ResultSet resultado = consulta.executeQuery()) {
                boolean hayFilas = false;
                while (resultado.next()) {
                    hayFilas = true;
                    html.append("<li><strong>")
                            .append(escapar(resultado.getString("tipo")))
                            .append("</strong>: ")
                            .append(escapar(resultado.getString("motivo")))
                            .append(" — evidencia ")
                            .append(escapar(resultado.getString("evidencia_id")))
                            .append("<pre>")
                            .append(escapar(resultado.getString("crudo")))
                            .append("</pre></li>");
                }
                if (!hayFilas) {
                    html.append("<li>No hay problemas registrados.</li>");
                }
            }
        }
    }

    private static void agregarConsultas(StringBuilder html, long version)
            throws Exception {
        String sql = """
                SELECT c.id, c.pregunta, r.json AS respuesta
                FROM consulta c
                LEFT JOIN respuesta r ON r.consulta_id = c.id
                WHERE c.version <= ?
                ORDER BY c.id
                """;

        try (Connection conexion = ConexionMySql.abrir();
             PreparedStatement consulta = conexion.prepareStatement(sql)) {
            consulta.setLong(1, version);

            try (ResultSet resultado = consulta.executeQuery()) {
                boolean hayFilas = false;
                while (resultado.next()) {
                    hayFilas = true;
                    html.append("<li><strong>")
                            .append(escapar(resultado.getString("id")))
                            .append("</strong><br>Pregunta: ")
                            .append(escapar(resultado.getString("pregunta")))
                            .append("<br>Respuesta: ")
                            .append(escapar(resultado.getString("respuesta")))
                            .append("</li>");
                }
                if (!hayFilas) {
                    html.append("<li>Aún no hay consultas guardadas.</li>");
                }
            }
        }
    }

    private static void agregarCorrecciones(StringBuilder html, long version)
            throws Exception {
        String sql = """
                SELECT c.id, c.tipo, f.nombre AS fuente, c.segundos,
                       c.desde_ordinal, c.motivo, c.investigador
                FROM correccion c
                JOIN fuente f ON f.id = c.fuente_id
                WHERE c.orden <= ?
                ORDER BY c.orden
                """;

        try (Connection conexion = ConexionMySql.abrir();
             PreparedStatement consulta = conexion.prepareStatement(sql)) {
            consulta.setLong(1, version);

            try (ResultSet resultado = consulta.executeQuery()) {
                boolean hayFilas = false;
                while (resultado.next()) {
                    hayFilas = true;
                    html.append("<li>")
                            .append(escapar(resultado.getString("id")))
                            .append(" — ")
                            .append(escapar(resultado.getString("tipo")))
                            .append(", fuente ")
                            .append(escapar(resultado.getString("fuente")))
                            .append(", segundos ")
                            .append(resultado.getInt("segundos"))
                            .append(", desde ordinal ")
                            .append(resultado.getInt("desde_ordinal"))
                            .append(", motivo: ")
                            .append(escapar(resultado.getString("motivo")))
                            .append(", investigador: ")
                            .append(escapar(resultado.getString("investigador")))
                            .append("</li>");
                }
                if (!hayFilas) {
                    html.append("<li>No hay correcciones registradas.</li>");
                }
            }
        }
    }

    private static String escapar(String texto) {
        if (texto == null) {
            return "";
        }
        return texto.replace("&", "&amp;")
                .replace("<", "&lt;")
                .replace(">", "&gt;")
                .replace("\"", "&quot;")
                .replace("'", "&#39;");
    }
}

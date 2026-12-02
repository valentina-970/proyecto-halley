package com.halley7;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.halley7.custodia.CustodiaMySql;
import com.halley7.custodia.RepositorioEvidencia;
import com.halley7.dominio.LecturaEntrada;
import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;

import com.halley7.informe.GeneradorInforme;
import java.nio.charset.StandardCharsets;

import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.sql.SQLException;
import java.util.concurrent.Executors;

public class Servidor {
    private static final ObjectMapper JSON = new ObjectMapper();

    private static void enviar(
            HttpExchange intercambio,
            int estado,
            JsonNode respuesta
    ) throws IOException {
        byte[] contenido = JSON.writeValueAsBytes(respuesta);
        intercambio.getResponseHeaders().set(
                "Content-Type", "application/json; charset=utf-8"
        );
        intercambio.sendResponseHeaders(estado, contenido.length);
        intercambio.getResponseBody().write(contenido);
    }

    private static JsonNode error(String mensaje) {
        return JSON.createObjectNode().put("error", mensaje);
    }

    private static String parametro(HttpExchange intercambio, String nombre) {
        String consulta = intercambio.getRequestURI().getRawQuery();

        if (consulta == null) {
            return null;
        }

        for (String parte : consulta.split("&")) {
            String[] par = parte.split("=", 2);

            if (par.length == 2
                    && URLDecoder.decode(par[0], StandardCharsets.UTF_8)
                    .equals(nombre)) {
                return URLDecoder.decode(par[1], StandardCharsets.UTF_8);
            }
        }

        return null;
    }

    private static void enviarHtml(
            HttpExchange intercambio,
            int estado,
            String contenido
    ) throws IOException {
        byte[] bytes = contenido.getBytes(StandardCharsets.UTF_8);
        intercambio.getResponseHeaders().set(
                "Content-Type", "text/html; charset=utf-8"
        );
        intercambio.sendResponseHeaders(estado, bytes.length);
        intercambio.getResponseBody().write(bytes);
    }

    public static void main(String[] args) throws IOException {
        RepositorioEvidencia repositorio = new CustodiaMySql();

        HttpServer servidor = HttpServer.create(
                new InetSocketAddress(8080), 0
        );

        servidor.createContext("/salud", intercambio -> {
            try (intercambio) {
                enviar(
                        intercambio,
                        200,
                        JSON.createObjectNode()
                                .put("servicio", "custodio")
                                .put("estado", "ok")
                );
            } catch (Exception excepcion) {
                excepcion.printStackTrace();
            }
        });

        servidor.createContext("/cadena/verificar", intercambio -> {
            try (intercambio) {
                if (!"GET".equals(intercambio.getRequestMethod())) {
                    enviar(intercambio, 405, error("Se requiere GET"));
                    return;
                }

                try {
                    JsonNode respuesta = repositorio.verificarCadena();
                    enviar(intercambio, 200, respuesta);
                } catch (SQLException excepcion) {
                    excepcion.printStackTrace();
                    enviar(
                            intercambio,
                            503,
                            error("MySQL no está disponible")
                    );
                } catch (Exception excepcion) {
                    excepcion.printStackTrace();
                    enviar(
                            intercambio,
                            500,
                            error("No se pudo verificar la cadena")
                    );
                }
            } catch (IOException excepcion) {
                excepcion.printStackTrace();
            }
        });

        servidor.createContext("/evidencia/lectura", intercambio -> {
            try (intercambio) {
                try {
                    if (!"POST".equals(intercambio.getRequestMethod())) {
                        enviar(intercambio, 405, error("Se requiere POST"));
                        return;
                    }

                    JsonNode cuerpo = JSON.readTree(
                            intercambio.getRequestBody()
                    );

                    if (cuerpo == null || !cuerpo.isObject()) {
                        enviar(
                                intercambio,
                                400,
                                error("El cuerpo debe ser JSON")
                        );
                        return;
                    }

                    JsonNode evento = cuerpo.get("evento");
                    JsonNode problema = cuerpo.get("problema");

                    if (evento != null && evento.isNull()) {
                        evento = null;
                    }
                    if (problema != null && problema.isNull()) {
                        problema = null;
                    }

                    JsonNode item = evento != null ? evento : problema;

                    if (item == null) {
                        enviar(
                                intercambio,
                                400,
                                error("Falta evento o problema")
                        );
                        return;
                    }

                    String evidenciaId = item.path("evidencia_id").asText();

                    LecturaEntrada lectura = new LecturaEntrada(
                            cuerpo.path("clave").asText(),
                            cuerpo.path("fuente").asText(),
                            cuerpo.path("linea").asText(),
                            evidenciaId,
                            evento,
                            problema
                    );

                    JsonNode respuesta = repositorio.agregar(lectura);
                    enviar(intercambio, 200, respuesta);

                } catch (IllegalArgumentException
                         | JsonProcessingException excepcion) {
                    enviar(intercambio, 400, error("Entrada inválida"));

                } catch (SQLException excepcion) {
                    excepcion.printStackTrace();
                    enviar(
                            intercambio,
                            503,
                            error("MySQL no está disponible")
                    );

                } catch (Exception excepcion) {
                    excepcion.printStackTrace();
                    enviar(
                            intercambio,
                            500,
                            error("No se pudo guardar la lectura")
                    );
                }
            } catch (IOException excepcion) {
                excepcion.printStackTrace();
            }
        });

        servidor.createContext("/evidencia/lote", intercambio -> {
            try (intercambio) {
                try {
                    if (!"POST".equals(intercambio.getRequestMethod())) {
                        enviar(intercambio, 405, error("Se requiere POST"));
                        return;
                    }

                    JsonNode cuerpo = JSON.readTree(
                            intercambio.getRequestBody()
                    );

                    if (cuerpo == null || !cuerpo.isObject()) {
                        enviar(
                                intercambio,
                                400,
                                error("El cuerpo debe ser un objeto JSON")
                        );
                        return;
                    }

                    JsonNode respuesta = repositorio.agregarLote(cuerpo);
                    enviar(intercambio, 200, respuesta);

                } catch (IllegalArgumentException
                         | JsonProcessingException excepcion) {
                    enviar(intercambio, 400, error("Lote inválido"));

                } catch (SQLException excepcion) {
                    excepcion.printStackTrace();
                    enviar(
                            intercambio,
                            503,
                            error("MySQL no está disponible")
                    );

                } catch (Exception excepcion) {
                    excepcion.printStackTrace();
                    enviar(
                            intercambio,
                            500,
                            error("No se pudo guardar el lote")
                    );
                }
            } catch (IOException excepcion) {
                excepcion.printStackTrace();
            }
        });

        servidor.createContext("/correcciones", intercambio -> {
            try (intercambio) {
                try {
                    if (!"POST".equals(intercambio.getRequestMethod())) {
                        enviar(intercambio, 405, error("Se requiere POST"));
                        return;
                    }

                    JsonNode cuerpo = JSON.readTree(
                            intercambio.getRequestBody()
                    );

                    if (cuerpo == null || !cuerpo.isObject()) {
                        enviar(
                                intercambio,
                                400,
                                error("El cuerpo debe ser un objeto JSON")
                        );
                        return;
                    }

                    JsonNode respuesta = repositorio.agregarCorreccion(cuerpo);
                    enviar(intercambio, 200, respuesta);

                } catch (IllegalArgumentException
                         | JsonProcessingException excepcion) {
                    enviar(intercambio, 400, error("Corrección inválida"));

                } catch (SQLException excepcion) {
                    excepcion.printStackTrace();
                    enviar(
                            intercambio,
                            503,
                            error("MySQL no está disponible")
                    );

                } catch (Exception excepcion) {
                    excepcion.printStackTrace();
                    enviar(
                            intercambio,
                            500,
                            error("No se pudo guardar la corrección")
                    );
                }
            } catch (IOException excepcion) {
                excepcion.printStackTrace();
            }
        });

        servidor.createContext("/snapshot", intercambio -> {
            try (intercambio) {
                try {
                    if (!"GET".equals(intercambio.getRequestMethod())) {
                        enviar(intercambio, 405, error("Se requiere GET"));
                        return;
                    }

                    String versionTexto = parametro(intercambio, "version");
                    String modo = parametro(intercambio, "evidencia");

                    if (versionTexto == null || versionTexto.isBlank()) {
                        enviar(
                                intercambio,
                                400,
                                error("Falta el parámetro version")
                        );
                        return;
                    }

                    if (modo == null || modo.isBlank()) {
                        modo = "original";
                    }

                    long version = Long.parseLong(versionTexto);
                    JsonNode snapshot = repositorio.obtenerSnapshot(version, modo);
                    enviar(intercambio, 200, snapshot);

                } catch (IllegalArgumentException excepcion) {
                    enviar(intercambio, 400, error(excepcion.getMessage()));

                } catch (java.net.ConnectException
                         | java.net.http.HttpTimeoutException excepcion) {
                    excepcion.printStackTrace();
                    enviar(
                            intercambio,
                            503,
                            error("Integrador Haskell no está disponible")
                    );

                } catch (SQLException excepcion) {
                    excepcion.printStackTrace();
                    enviar(
                            intercambio,
                            503,
                            error("MySQL o el integrador no están disponibles")
                    );

                } catch (Exception excepcion) {
                    excepcion.printStackTrace();
                    enviar(
                            intercambio,
                            500,
                            error("No se pudo construir el snapshot")
                    );
                }
            } catch (IOException excepcion) {
                excepcion.printStackTrace();
            }
        });

        servidor.createContext("/informe", intercambio -> {
            try (intercambio) {
                try {
                    if (!"GET".equals(intercambio.getRequestMethod())) {
                        enviar(intercambio, 405, error("Se requiere GET"));
                        return;
                    }

                    String modo = parametro(intercambio, "evidencia");
                    if (modo == null || modo.isBlank()) {
                        modo = "original";
                    }

                    String html = new GeneradorInforme(repositorio).generar(modo);
                    enviarHtml(intercambio, 200, html);

                } catch (IllegalArgumentException excepcion) {
                    enviar(intercambio, 400, error(excepcion.getMessage()));

                } catch (java.net.ConnectException
                         | java.net.http.HttpTimeoutException excepcion) {
                    excepcion.printStackTrace();
                    enviar(
                            intercambio,
                            503,
                            error("Integrador Haskell no está disponible")
                    );

                } catch (SQLException excepcion) {
                    excepcion.printStackTrace();
                    enviar(
                            intercambio,
                            503,
                            error("MySQL no está disponible")
                    );

                } catch (Exception excepcion) {
                    excepcion.printStackTrace();
                    enviar(
                            intercambio,
                            500,
                            error("No se pudo generar el informe")
                    );
                }
            } catch (IOException excepcion) {
                excepcion.printStackTrace();
            }
        });

        servidor.createContext("/estado", intercambio -> {
            try (intercambio) {
                if (!"GET".equals(intercambio.getRequestMethod())) {
                    enviar(intercambio, 405, error("Se requiere GET"));
                    return;
                }

                try {
                    enviar(intercambio, 200, repositorio.estado());
                } catch (SQLException excepcion) {
                    excepcion.printStackTrace();
                    enviar(intercambio, 503, error("MySQL no está disponible"));
                } catch (Exception excepcion) {
                    excepcion.printStackTrace();
                    enviar(intercambio, 500, error("No se pudo consultar el estado"));
                }
            } catch (IOException excepcion) {
                excepcion.printStackTrace();
            }
        });

        servidor.setExecutor(Executors.newFixedThreadPool(8));
        servidor.start();

        System.out.println(
                "Custodio Java escuchando en http://localhost:8080"
        );
    }
}

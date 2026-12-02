package com.halley7;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.halley7.custodia.CustodiaMySql;
import com.halley7.custodia.RepositorioEvidencia;
import com.halley7.dominio.LecturaEntrada;
import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;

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

        servidor.setExecutor(Executors.newFixedThreadPool(8));
        servidor.start();

        System.out.println(
                "Custodio Java escuchando en http://localhost:8080"
        );
    }
}

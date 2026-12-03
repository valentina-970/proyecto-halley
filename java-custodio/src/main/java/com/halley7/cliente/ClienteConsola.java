package com.halley7.cliente;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;

import java.io.BufferedReader;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.util.Scanner;

public final class ClienteConsola {
    private static final ObjectMapper JSON = new ObjectMapper();
    private static final HttpClient HTTP = HttpClient.newHttpClient();

    private static final String ESTACION =
            "http://localhost:8083";
    private static final String CUSTODIO =
            "http://localhost:8080";

    private ClienteConsola() {}

    public static void main(String[] args) {
        String investigador = "ana";

        for (String argumento : args) {
            if (argumento.startsWith("--investigador=")) {
                investigador = argumento.substring(
                        "--investigador=".length()
                );
            }
        }

        System.out.println("Cliente Halley-7");
        System.out.println("Investigador: " + investigador);
        mostrarAyuda();

        try (Scanner teclado = new Scanner(System.in)) {
            while (true) {
                System.out.print("\nComando > ");
                String comando = teclado.nextLine().trim().toLowerCase();

                if ("salir".equals(comando)) {
                    break;
                }

                try {
                    switch (comando) {
                        case "linea" ->
                                enviarLinea(teclado);

                        case "preguntar" ->
                                enviarPregunta(teclado, investigador);

                        case "suscribir" ->
                                enviarSuscripcion(teclado, investigador);

                        case "corregir" ->
                                enviarCorreccion(teclado, investigador);

                        case "reconstruir" ->
                                reconstruir(teclado);

                        case "verificar" ->
                                consultarCustodio("/cadena/verificar");

                        case "informe" ->
                                consultarCustodio(
                                        "/informe?evidencia=original"
                                );

                        case "alertas" ->
                                escucharAlertas(investigador);

                        case "ayuda", "help" ->
                                mostrarAyuda();

                        default ->
                                System.out.println(
                                        "Comando desconocido. Escribe ayuda."
                                );
                    }
                } catch (Exception excepcion) {
                    System.out.println(
                            "No se pudo completar el comando: "
                                    + excepcion.getMessage()
                    );
                }
            }
        }

        System.out.println("Cliente cerrado.");
    }

    private static void enviarLinea(Scanner teclado) throws Exception {
        System.out.print("Fuente: ");
        String fuente = teclado.nextLine().trim();

        System.out.print("Línea cruda: ");
        String linea = teclado.nextLine();

        ObjectNode cuerpo = JSON.createObjectNode()
                .put("fuente", fuente)
                .put("linea", linea);

        enviarPost(ESTACION + "/lectura", cuerpo);
    }

    private static void enviarPregunta(
            Scanner teclado,
            String investigador
    ) throws Exception {
        System.out.print("Evidencia (original/corregida): ");
        String modo = leerModo(teclado);

        System.out.println("Pega la pregunta como JSON en una sola línea:");
        JsonNode pregunta = leerObjetoJson(teclado);

        ObjectNode cuerpo = JSON.createObjectNode()
                .put("investigador", investigador)
                .put("evidencia", modo);
        cuerpo.set("pregunta", pregunta);

        enviarPost(ESTACION + "/consultas", cuerpo);
    }

    private static void enviarSuscripcion(
            Scanner teclado,
            String investigador
    ) throws Exception {
        System.out.print("Evidencia (original/corregida): ");
        String modo = leerModo(teclado);

        System.out.println("Pega la pregunta como JSON en una sola línea:");
        JsonNode pregunta = leerObjetoJson(teclado);

        ObjectNode cuerpo = JSON.createObjectNode()
                .put("investigador", investigador)
                .put("evidencia", modo);
        cuerpo.set("pregunta", pregunta);

        enviarPost(ESTACION + "/suscripciones", cuerpo);
    }

    private static void enviarCorreccion(
            Scanner teclado,
            String investigador
    ) throws Exception {
        System.out.println(
                "Pega la corrección como JSON en una sola línea."
        );
        ObjectNode correccion = (ObjectNode) leerObjetoJson(teclado);

        if (!correccion.has("investigador")) {
            correccion.put("investigador", investigador);
        }

        enviarPost(ESTACION + "/correcciones", correccion);
    }

    private static void reconstruir(Scanner teclado) throws Exception {
        System.out.print("Id de consulta: ");
        String id = teclado.nextLine().trim();

        consultarCustodio(
                "/consultas/" + id + "/reconstruir"
        );
    }

    private static void consultarCustodio(String ruta) throws Exception {
        HttpRequest solicitud = HttpRequest.newBuilder()
                .uri(URI.create(CUSTODIO + ruta))
                .GET()
                .build();

        HttpResponse<String> respuesta = HTTP.send(
                solicitud,
                HttpResponse.BodyHandlers.ofString()
        );

        imprimirRespuesta(respuesta.statusCode(), respuesta.body());
    }

    private static void enviarPost(
            String url,
            JsonNode cuerpo
    ) throws Exception {
        HttpRequest solicitud = HttpRequest.newBuilder()
                .uri(URI.create(url))
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(cuerpo.toString()))
                .build();

        HttpResponse<String> respuesta = HTTP.send(
                solicitud,
                HttpResponse.BodyHandlers.ofString()
        );

        imprimirRespuesta(respuesta.statusCode(), respuesta.body());
    }

    private static void escucharAlertas(String investigador)
            throws Exception {
        String url = ESTACION
                + "/alertas/stream?investigador="
                + investigador;

        HttpRequest solicitud = HttpRequest.newBuilder()
                .uri(URI.create(url))
                .header("Accept", "text/event-stream")
                .GET()
                .build();

        HttpResponse<InputStream> respuesta = HTTP.send(
                solicitud,
                HttpResponse.BodyHandlers.ofInputStream()
        );

        System.out.println("Alertas (Ctrl+C para detener):");

        try (BufferedReader lector = new BufferedReader(
                new InputStreamReader(
                        respuesta.body(),
                        StandardCharsets.UTF_8
                ))) {
            String linea;
            while ((linea = lector.readLine()) != null) {
                if (linea.startsWith("data:")) {
                    System.out.println(linea.substring(5).trim());
                }
            }
        }
    }

    private static JsonNode leerObjetoJson(Scanner teclado)
            throws Exception {
        String texto = teclado.nextLine();
        JsonNode nodo = JSON.readTree(texto);

        if (nodo == null || !nodo.isObject()) {
            throw new IllegalArgumentException(
                    "Debes introducir un objeto JSON"
            );
        }

        return nodo;
    }

    private static String leerModo(Scanner teclado) {
        String modo = teclado.nextLine().trim().toLowerCase();

        if (!"corregida".equals(modo)) {
            return "original";
        }

        return modo;
    }

    private static void imprimirRespuesta(int estado, String contenido) {
        System.out.println("HTTP " + estado);
        System.out.println(contenido);
    }

    private static void mostrarAyuda() {
        System.out.println("""
                Comandos:
                  linea        Enviar fuente y línea a Elixir
                  preguntar    Consultar al servicio central
                  suscribir    Crear una suscripción
                  alertas      Escuchar alertas en tiempo real
                  corregir     Enviar una corrección
                  reconstruir Reconstruir una consulta guardada
                  verificar    Verificar la cadena de custodia
                  informe      Mostrar el informe HTML original
                  ayuda        Mostrar estos comandos
                  salir        Cerrar el cliente
                """);
    }
}

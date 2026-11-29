package com.halley7;

import com.sun.net.httpserver.HttpServer;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;

public class Servidor {

    public static void main(String[] args) throws IOException {
        HttpServer servidor = HttpServer.create(
                new InetSocketAddress(8080),
                0
        );

        servidor.createContext("/salud", intercambio -> {
            byte[] respuesta =
                    "{\"servicio\":\"custodio\",\"estado\":\"ok\"}"
                            .getBytes(StandardCharsets.UTF_8);

            intercambio.getResponseHeaders().set(
                    "Content-Type",
                    "application/json; charset=utf-8"
            );
            intercambio.sendResponseHeaders(200, respuesta.length);

            try (var cuerpo = intercambio.getResponseBody()) {
                cuerpo.write(respuesta);
            }
        });

        servidor.start();
        System.out.println("Custodio Java escuchando en http://localhost:8080");
    }
}

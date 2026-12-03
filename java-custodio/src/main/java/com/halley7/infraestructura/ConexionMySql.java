package com.halley7.infraestructura;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;

public final class ConexionMySql {
    private static final String URL =
            "jdbc:mysql://" + System.getenv().getOrDefault("HALLEY_MYSQL", "127.0.0.1:3307") + "/halley7?connectionTimeZone=UTC";

    private ConexionMySql() {
    }

    public static Connection abrir() throws SQLException {
        String usuario = System.getenv("MYSQL_APP_USER");
        String clave = System.getenv("MYSQL_APP_PASSWORD");

        if (usuario == null || clave == null) {
            throw new SQLException(
                    "Faltan MYSQL_APP_USER o MYSQL_APP_PASSWORD en el entorno"
            );
        }

        return DriverManager.getConnection(URL, usuario, clave);
    }
}

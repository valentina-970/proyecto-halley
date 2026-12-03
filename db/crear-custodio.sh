#!/bin/bash
# El entrypoint oficial de MySQL puede cargar este archivo con `source`.
(
  set -eu
  export LC_ALL=C
  if [[ $MYSQL_APP_USER != custodio || ! $MYSQL_APP_PASSWORD =~ ^[a-zA-Z0-9]+$ ]]; then
    echo 'Se requiere el usuario custodio y una clave local alfanumérica.' >&2
    exit 1
  fi
  MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql --protocol=socket -u root <<SQL
CREATE USER IF NOT EXISTS 'custodio'@'%' IDENTIFIED BY '${MYSQL_APP_PASSWORD}';
SOURCE /opt/halley/permisos.sql
SQL
)

#!/usr/bin/env bash
# Restaura uma cópia feita por backup.sh em um banco NOVO e, se pedido, extrai os arquivos em uma pasta nova.
# Nunca grava por cima: trocar o banco em uso é um passo manual. Ver docs/producao.md.
# Uso: MYSQL_CONTAINER=... ./restore.sh cópia.tar banco_novo [pasta_nova]
set -euo pipefail
umask 077

COPY="$1"; DATABASE="$2"; FILES="${3:-}"
MYSQL_CONTAINER="${MYSQL_CONTAINER:-$(docker ps -q -f name=infra-shared_mysql | head -1)}"
[[ "$DATABASE" =~ ^[a-z0-9_]+$ ]] || { echo "Nome de banco inválido"; exit 1; }
[[ -z "$FILES" || ! -e "$FILES" ]] || { echo "A pasta $FILES já existe"; exit 1; }

mysql_in() { docker exec -i "$MYSQL_CONTAINER" sh -c 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" exec mysql -uroot "$@"' _ "$@"; }

# Falha se o banco já existir.
mysql_in -e "CREATE DATABASE $DATABASE CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci"
tar xOf "$COPY" banco.sql.gz | gzip -dc | mysql_in "$DATABASE"
mysql_in "$DATABASE" -e "SELECT (SELECT COUNT(*) FROM tenants) empresas, (SELECT COUNT(*) FROM crm_leads) contatos, (SELECT COUNT(*) FROM crm_messages) mensagens, (SELECT COUNT(*) FROM crm_files) arquivos, (SELECT MAX(migration) FROM migrations) versao"

if [[ -n "$FILES" ]]; then
  mkdir -p "$FILES"
  tar xOf "$COPY" arquivos.tar.gz | tar xzf - -C "$FILES"
  echo "Arquivos em $FILES: $(find "$FILES" -type f | wc -l)"
fi

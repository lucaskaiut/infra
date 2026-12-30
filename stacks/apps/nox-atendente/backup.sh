#!/usr/bin/env bash
# Cópia do banco e dos arquivos do Nox Atendente, no padrão dos outros projetos da Contabo.
# Uso: ./backup.sh [arquivo.env]     Agendar no cron, uma vez por dia. Ver docs/producao.md.
set -euo pipefail
umask 077

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${1:-$DIR/.env.backup}"
if [[ -f "$ENV_FILE" ]]; then set -a; source "$ENV_FILE"; set +a; fi

STACK="${STACK:-infra-app-nox-atendente}"
BACKUP_ROOT="${BACKUP_ROOT:-/var/backups/nox-atendente}"
# Um contato excluído continua nas cópias até elas vencerem.
RETENTION_DAYS="${RETENTION_DAYS:-7}"
DATABASE="${MYSQL_DATABASE:-nox_atendente}"
MYSQL_CONTAINER="${MYSQL_CONTAINER:-$(docker ps -q -f name=infra-shared_mysql | head -1)}"
APP_CONTAINER="${APP_CONTAINER:-$(docker ps -q -f name="${STACK}_app" | head -1)}"
NAME="nox-atendente_$(date -u +%Y%m%d_%H%M%S).tar"

log() { echo "[$(date '+%F %T')] $*"; }
[[ -n "$MYSQL_CONTAINER" && -n "$APP_CONTAINER" ]] || { log "ERRO: contêiner do MySQL ou da API não encontrado"; exit 1; }

mkdir -p "$BACKUP_ROOT"
WORK="$(mktemp -d "$BACKUP_ROOT/.tmp.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

# A senha fica dentro do contêiner: não aparece na lista de processos do servidor.
log "Banco $DATABASE"
docker exec "$MYSQL_CONTAINER" sh -c \
  'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" exec mysqldump -uroot --single-transaction --routines --triggers --hex-blob --no-tablespaces "$1"' _ "$DATABASE" \
  | gzip > "$WORK/banco.sql.gz"
gzip -dc "$WORK/banco.sql.gz" | tail -1 | grep -q "Dump completed" || { log "ERRO: a cópia do banco ficou incompleta"; exit 1; }

log "Arquivos"
docker exec "$APP_CONTAINER" tar czf - -C /var/www/html/storage app > "$WORK/arquivos.tar.gz"
gzip -t "$WORK/arquivos.tar.gz"

tar cf "$BACKUP_ROOT/$NAME" -C "$WORK" banco.sql.gz arquivos.tar.gz
log "Gravado $BACKUP_ROOT/$NAME ($(du -h "$BACKUP_ROOT/$NAME" | cut -f1))"

if [[ -n "${R2_BUCKET:-}" ]]; then
  export RCLONE_CONFIG_S3_TYPE=s3 RCLONE_CONFIG_S3_PROVIDER=Cloudflare RCLONE_CONFIG_S3_ACL=private
  export RCLONE_CONFIG_S3_ACCESS_KEY_ID="$R2_ACCESS_KEY_ID" RCLONE_CONFIG_S3_SECRET_ACCESS_KEY="$R2_SECRET_ACCESS_KEY" RCLONE_CONFIG_S3_ENDPOINT="$R2_ENDPOINT"
  rclone copyto "$BACKUP_ROOT/$NAME" "s3:$R2_BUCKET/nox-atendente/$NAME" --s3-no-check-bucket
  rclone delete "s3:$R2_BUCKET/nox-atendente/" --s3-no-check-bucket --min-age "${RETENTION_DAYS}d"
  log "Enviado para o R2"
else
  log "AVISO: sem R2, a cópia fica só neste servidor"
fi

find "$BACKUP_ROOT" -maxdepth 1 -name 'nox-atendente_*.tar' -mtime "+$((RETENTION_DAYS - 1))" -delete
# Sem isto, a Nox é avisada depois de OPS_BACKUP_MAX_HOURS.
docker exec "$APP_CONTAINER" su-exec www-data php artisan ops:backup-done
log "Pronto"

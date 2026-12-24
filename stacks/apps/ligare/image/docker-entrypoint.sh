#!/bin/sh
set -eu
cd /var/www/html
mkdir -p storage/app/public storage/app/private storage/framework/cache/data storage/framework/sessions storage/framework/views storage/logs bootstrap/cache
chown -R www-data:www-data storage bootstrap/cache 2>/dev/null || true
chmod -R ug+rwX storage bootstrap/cache

role="${CONTAINER_ROLE:-web}"

wait_for_table() {
  table="${1:-}"
  echo "Aguardando MySQL${table:+ e a tabela ${table}}..."
  i=0
  while [ "$i" -lt 120 ]; do
    if WAIT_TABLE="$table" php -r "
      try {
        \$pdo = new PDO(
          'mysql:host=' . getenv('DB_HOST') . ';port=' . (getenv('DB_PORT') ?: '3306') . ';dbname=' . getenv('DB_DATABASE'),
          getenv('DB_USERNAME'),
          getenv('DB_PASSWORD')
        );
        \$t = getenv('WAIT_TABLE');
        \$pdo->query(\$t ? 'select 1 from \`' . \$t . '\` limit 1' : 'select 1');
        exit(0);
      } catch (Throwable \$e) {
        exit(1);
      }
    " 2>/dev/null; then
      return 0
    fi
    i=$((i + 1))
    sleep 2
  done
  echo "MySQL inacessível ou tabela ${table} ausente" >&2
  return 1
}

# Marca de migrations aplicadas para esta versão do código: worker, agendador e
# discadora só sobem depois que o web migrou (evita código novo em schema velho).
MIGRATIONS_HASH=$(ls database/migrations | md5sum | cut -c1-12)
MARK="/var/www/html/storage/app/public/.migrated-${MIGRATIONS_HASH}"

wait_for_migrations() {
  echo "Aguardando migrations da versão ${MIGRATIONS_HASH}..."
  i=0
  while [ ! -f "$MARK" ]; do
    i=$((i + 1))
    if [ "$i" -gt 300 ]; then
      echo "Migrations não concluídas em 10 min" >&2
      exit 1
    fi
    sleep 2
  done
}

case "$role" in
  worker)
    wait_for_migrations
    exec su-exec www-data php artisan queue:work --sleep=3 --tries=3 --max-time=3600
    ;;
  scheduler)
    wait_for_migrations
    # schedule:work alinha ao minuto e não pula execuções.
    exec su-exec www-data php artisan schedule:work --no-interaction
    ;;
  dialer)
    # Discadora: um processo só (réplica única), ciclo de 1 s, sai limpo no SIGTERM.
    wait_for_migrations
    exec su-exec www-data php artisan dialer:run
    ;;
esac

# Web: aguarda só a conexão (banco novo ainda não tem tabelas).
wait_for_table ""

echo "Rodando migrations (com trava para várias réplicas)..."
# Falha na migration derruba o contêiner: o Swarm não promove a versão nova
# (failure_action: rollback) em vez de rodar código novo em schema velho.
if ! flock /var/www/html/storage/app/public/.migrate.lock php artisan migrate --force; then
  echo "ERRO: migrations falharam" >&2
  exit 1
fi
touch "$MARK"
find /var/www/html/storage/app/public -maxdepth 1 -name '.migrated-*' ! -name ".migrated-${MIGRATIONS_HASH}" -delete 2>/dev/null || true

php artisan optimize:clear --no-interaction >/dev/null 2>&1 || true
php artisan config:cache --no-interaction >/dev/null 2>&1 || true
php artisan route:cache --no-interaction >/dev/null 2>&1 || true

exec /usr/bin/supervisord -c /etc/supervisord.conf

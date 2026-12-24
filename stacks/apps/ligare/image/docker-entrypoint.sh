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

case "$role" in
  worker)
    wait_for_table jobs
    exec su-exec www-data php artisan queue:work --sleep=3 --tries=3 --max-time=3600
    ;;
  scheduler)
    wait_for_table jobs
    exec su-exec www-data sh -c 'while true; do php artisan schedule:run --no-interaction; sleep 60; done'
    ;;
  dialer)
    # Discadora: um processo só (réplica única), ciclo de 1 s, sai limpo no SIGTERM.
    wait_for_table agent_sessions
    exec su-exec www-data php artisan dialer:run
    ;;
esac

# Web: aguarda só a conexão (banco novo ainda não tem tabelas).
wait_for_table ""

echo "Rodando migrations (com trava para várias réplicas)..."
flock /var/www/html/storage/app/public/.migrate.lock \
  php artisan migrate --force \
  || echo "AVISO: migrations falharam — o contêiner sobe com o schema atual" >&2

php artisan optimize:clear --no-interaction >/dev/null 2>&1 || true
php artisan config:cache --no-interaction >/dev/null 2>&1 || true
php artisan route:cache --no-interaction >/dev/null 2>&1 || true

exec /usr/bin/supervisord -c /etc/supervisord.conf

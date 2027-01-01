#!/bin/sh
set -eu
cd /var/www/html

echo "Aguardando o MySQL..."
i=0
until php -r 'new PDO("mysql:host=".getenv("DB_HOST").";port=".(getenv("DB_PORT") ?: "3306").";dbname=".getenv("DB_DATABASE"), getenv("DB_USERNAME"), getenv("DB_PASSWORD"));' 2>/dev/null; do
  i=$((i + 1))
  [ "$i" -lt 60 ] || { echo "MySQL indisponível" >&2; exit 1; }
  sleep 2
done

# Migration com erro derruba o contentor: o Swarm mantém a versão anterior no ar.
php artisan migrate --force --no-interaction
php artisan config:cache --no-interaction
php artisan route:cache --no-interaction
chown -R www-data:www-data storage bootstrap/cache

exec /usr/bin/supervisord -c /etc/supervisord.conf

# Daily Feeling (API)

Stack Swarm `infra-app-daily-feeling` para a API Laravel do monorepo
`lucaskaiut/daily-feeling` (subpasta `api/`). O frontend (`web/`) fica na Vercel
(projeto `daily-feeling`) em `https://daily-feeling.noxtecnologias.com.br`.

- Hostname API: `daily-feeling-api.noxtecnologias.com.br` (TLS via Traefik/Let's Encrypt).
- Serviços: `app` (2 réplicas, nginx + php-fpm), `worker` e `scheduler`.
- Banco: MySQL compartilhado (`infra_shared`, host `mysql`), base `daily_feeling`.
- Volume `daily_feeling_storage` em `storage/app`.
- Auth: Google OAuth (credenciais via `[Habilitação]` do fundador) + sessão/API conforme o app.

## Deploy

```bash
cd ~/infra
./ci/deploy-app.sh daily-feeling
```

Jenkins: job `deploy-daily-feeling-webhook` (push em `main` com mudanças em `api/`).
Credencial do webhook: `daily-feeling-webhook-token`.

## Banco (uma vez)

```sql
CREATE DATABASE IF NOT EXISTS daily_feeling CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS 'daily_feeling'@'%' IDENTIFIED BY '<senha>';
GRANT ALL PRIVILEGES ON daily_feeling.* TO 'daily_feeling'@'%';
FLUSH PRIVILEGES;
```

As migrations correm no arranque do serviço `app`.

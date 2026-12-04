# KN Serviços (API)

Stack Swarm `infra-app-knservicos` para a API Laravel do monorepo
`lucaskaiut/knservicos` (subpasta `api/`). O frontend (`web/`) está na Vercel
(projeto `knservicos`) em `https://knservicos.noxtecnologias.com.br`.

- Hostname: `knservicos-api.noxtecnologias.com.br` (TLS via Traefik/Let's Encrypt).
- Serviços: `app` (2 réplicas, nginx + php-fpm), `worker` (fila database: e-mails, NFS-e) e
  `scheduler` (limpezas, faturamento recorrente, avisos, backups).
- Banco: MySQL compartilhado (`infra_shared`, host `mysql`), base `knservicos`.
- Arquivos (fotos, assinaturas, XML, backups): volume `knservicos_storage` em `storage/app`.
- Auth: Sanctum SPA (cookie) com `SESSION_DOMAIN=.noxtecnologias.com.br`.

## Deploy

```bash
cd ~/infra
./ci/deploy-app.sh knservicos
```

## Banco (uma vez)

```sql
CREATE DATABASE IF NOT EXISTS knservicos CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS 'knservicos'@'%' IDENTIFIED BY '<senha>';
GRANT ALL PRIVILEGES ON knservicos.* TO 'knservicos'@'%';
GRANT ALL PRIVILEGES ON knservicos_restore_check.* TO 'knservicos'@'%';
FLUSH PRIVILEGES;
```

Migrations correm no arranque do `app`. Ambiente de demonstração: dados fictícios carregados com
`php artisan db:seed --force` (uma vez). Antes da entrada em produção real, recriar a base sem seed.

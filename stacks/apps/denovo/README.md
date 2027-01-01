# De novo (API)

Stack Swarm `infra-app-denovo` para a API Laravel do monorepo `lucaskaiut/denovo` (subpasta `api/`).
O app (`web/`, Next.js) está na Vercel, projeto `denovo`, em `https://denovo.noxtecnologias.com.br`.

- Hostname: `denovo-api.noxtecnologias.com.br` (TLS via Traefik/Let's Encrypt).
- Serviço único: `app` (nginx + php-fpm). Não há fila nem tarefas agendadas.
- Banco: MySQL compartilhado (`infra_shared`, host `mysql`), base e usuário `denovo`.
- A API recusa (403) quem não enviar `X-Bff-Key`; só o Next.js conhece o valor.

Deploy: `cd ~/infra && ./ci/deploy-app.sh denovo`. As migrations correm no arranque.

Esqueceram a senha: `docker exec $(docker ps -qf name=infra-app-denovo_app | head -1) php artisan denovo:nova-senha email@exemplo.com`.

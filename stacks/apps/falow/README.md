# Falow (API)

Stack Swarm `infra-app-falow` para a API Laravel do monorepo `lucaskaiut/falow` (subpasta `api/`).
O painel (`web/`) fica em `https://app.falow.api.br`, fora desta stack.

- Hostname: `api.falow.api.br` (TLS via Traefik/Let's Encrypt).
- Serviços: `app` (nginx + php-fpm, corre as migrations no arranque), `worker` (envios e webhooks) e `scheduler`.
- Banco: MySQL compartilhado (`infra_shared`, host `mysql`), base `falow`.
- Arquivos: volume externo `falow_falow_storage` em `storage/app`.

## Deploy

Automático: push na `main` do repo `falow` com alterações em `api/` (job `deploy-falow-webhook`).

Manual:

```bash
cd ~/infra
./ci/deploy-app.sh falow
```

## Transcriber

`infra-app-falow_transcriber` (imagem `local/falow-transcriber:latest`, código em `falow/docker/transcriber`)
foi criado à parte e **não** é atualizado por este deploy. A API acede-lhe em `http://transcriber:8000/transcribe`.

Não use `docker stack deploy --prune` nesta stack: o serviço usa o mesmo namespace e seria removido.

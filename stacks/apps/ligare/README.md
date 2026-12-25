# Ligare (API, discadora e Asterisk)

Stack Swarm `infra-app-ligare` do monorepo `lucaskaiut/ligare`: a API Laravel fica em `api/` e o Asterisk em `telephony/asterisk/`. O frontend (`web/`) está na Vercel (projeto `ligare`), em `https://ligare.noxtecnologias.com.br`.

- Hostname da API: `ligare-api.noxtecnologias.com.br`. É um registro A sem proxy, com TLS emitido pelo Traefik e Let's Encrypt.
- Rotas do Traefik:
  - a API inteira, **exceto `/api/internal`**, que é exclusiva do Asterisk;
  - `/ws`, o WebSocket SIP dos ramais (navegador → Asterisk:8088).

## Serviços

| Serviço | Papel | Réplicas |
|---|---|---|
| `app` | nginx + php-fpm; roda as migrations no arranque, com trava | 2 |
| `worker` | fila `database` (importações) | 1 |
| `scheduler` | `schedule:work` (reconciliação de chamadas, ramais, limpeza) | 1 |
| `dialer` | `php artisan dialer:run`, o power dialer, com ciclo de 1 s. **Uma réplica só** | 1 |
| `asterisk` | PBX: ramais WebRTC, operadora simulada e tronco Directcall | 1 |

- Redes:
  - `infra_edge`, do Traefik;
  - `infra_shared`, do MySQL;
  - `internal`, a rede overlay própria 10.250.37.0/24. Nela, a API se chama `ligare-app` e o Asterisk `ligare-asterisk`.
- O AMI (5038) só aceita conexões dessa sub-rede e não tem porta publicada.
- No host só é publicada a mídia: **RTP UDP 10000-10099**, em modo host, o que dá cerca de 30 chamadas simultâneas com tronco. O SIP do tronco sai por NAT, com registro ativo, e não tem porta de entrada.

## Arquivos de ambiente

Os três ficam só na VPS, com chmod 600.

- `.env`: a API. Inclui `TELEPHONY_AMI_SECRET` e `TELEPHONY_EVENTS_TOKEN`.
- `.env.asterisk`: o Asterisk. `AMI_SECRET` e `LIGARE_EVENTS_TOKEN` devem ser **iguais** às variáveis do `.env`. O Asterisk não recebe a senha do banco nem a `APP_KEY`.
- `.env.backup`: as credenciais do R2 para o `backup.sh`.

### Variáveis importantes

| Variável | Onde | Para quê |
|---|---|---|
| `SESSION_DOMAIN=.noxtecnologias.com.br`, `SESSION_COOKIE=ligare_session` | `.env` | Sanctum SPA. Os nomes são próprios para não colidir com outros sistemas no mesmo domínio (o CSRF usa `LIGARE-XSRF-TOKEN`). |
| `TELEPHONY_WS_URL=wss://ligare-api.noxtecnologias.com.br/ws` | `.env` | Endereço que o softphone usa. |
| `TELEPHONY_TRUNK_AVAILABLE` | `.env` | `true` libera a opção Directcall em Ajustes → Telefonia. |
| `TELEPHONY_MAX_CONCURRENT_CALLS=30` | `.env` | Teto da instalação, compatível com a faixa RTP. |
| `LIGARE_ENFORCE_DIAL_WINDOW=true` | `.env` | Janela legal de discagem. Não vale na operadora simulada. |
| `PUBLIC_IP`, `RTP_START`, `RTP_END` | `.env.asterisk` | ICE/NAT. Se mudar a faixa, ajuste também as portas em `docker-stack.yml`. |
| `DC_SIP_HOST`, `DC_USERNAME`, `DC_PASSWORD`, `DC_CALLER_ID` (e opcionais `DC_*`) | `.env.asterisk` | Tronco Directcall. **Pendente:** preencher quando as credenciais de produção forem confirmadas. |

## Deploy

```bash
cd ~/infra
./ci/deploy-app.sh ligare
```

O deploy:
1. atualiza o clone em `stacks/apps/ligare/ligare`;
2. constrói `local/ligare-api` e `local/ligare-asterisk`;
3. faz o `docker stack deploy`;
4. força a atualização dos cinco serviços.

A API sobe em `start-first`. O Asterisk e a discadora sobem em `stop-first`, porque usam portas de host e precisam de execução única. **Atualizar o Asterisk derruba as ligações em andamento**, então faça isso fora do horário de operação.

### Ligar a Directcall

1. Preencha os `DC_*` em `.env.asterisk`.
2. Defina `TELEPHONY_TRUNK_AVAILABLE=true` em `.env`.
3. Rode `./ci/deploy-app.sh ligare`.
4. Em Ajustes → Telefonia, escolha Directcall.
5. Confira o registro com `docker exec $(docker ps -q -f name=infra-app-ligare_asterisk) asterisk -rx "pjsip show registrations"`.

## Rollback

```bash
cd ~/infra/stacks/apps/ligare/ligare
git fetch --unshallow origin main # o clone do deploy é raso (--depth 1)
git log --oneline | head          # escolha o commit bom
git checkout <commit>             # HEAD destacado
cd ~/infra && APP_GIT_BRANCH=<commit> ./ci/deploy-app.sh ligare   # ou rode build + stack deploy manualmente
cd stacks/apps/ligare/ligare && git checkout main                  # volte para main depois
```

As migrations não são revertidas automaticamente. Se a versão nova trouxe migrations, avalie `php artisan migrate:rollback --step=N` dentro do contêiner `app` **antes** de voltar a imagem.

## Primeira instalação (já feita em 24/12/2026)

```bash
CREATE DATABASE ligare CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;  -- usuário ligare@'%' com ALL em ligare.*
docker exec -e LIGARE_ADMIN_PASSWORD=... <app> php artisan ligare:install --name=... --document=... --email=... \
  --domain=ligare.noxtecnologias.com.br --admin-name=... --admin-email=... --admin-document=...
```

- O login inicial do administrador está em `.admin-initial` (chmod 600). Troque a senha e apague o arquivo.
- Seeders de demonstração **não** rodam em produção.

## Backup

`backup.sh` faz o dump da base `ligare` e do storage, compacta e envia para o R2 em `ligare/`. A retenção é de 7 dias (`RETENTION_HOURS=168`).

O cron roda todo dia às 03:30 (horário do servidor):

```
30 3 * * * cd /home/kaiut/infra/stacks/apps/ligare && ./backup.sh .env.backup >> /home/kaiut/backups/ligare/cron.log 2>&1
```

## Verificação rápida

```bash
curl -s -o /dev/null -w '%{http_code}\n' https://ligare-api.noxtecnologias.com.br/up                       # 200
curl -s -o /dev/null -w '%{http_code}\n' https://ligare-api.noxtecnologias.com.br/api/internal/telephony/operators  # 404
docker service ls | grep ligare
docker service logs --since 10m infra-app-ligare_asterisk | grep ligare-sync
```

## Proteções

- `TRUSTED_PROXIES=10.0.1.0/24` (a rede `infra_edge`, onde está o Traefik) no `.env`: sem isso todo cliente teria o IP do proxy e o limite de login seria global.
- `/api/internal` é bloqueado no Traefik (regra do router) e no nginx (pedido com `X-Forwarded-For`), além do token e da checagem na própria aplicação.
- Worker, agendador e discadora esperam a marca `.migrated-<hash>` gravada pelo `app` depois das migrations. Migration com erro derruba o `app`, e o Swarm faz o rollback.

## Dados de demonstração

Criados com `db:seed --class=DemoDataSeeder` (80 contatos na faixa (41) 90000-xxxx, 3 campanhas, ~180 ligações simuladas, oportunidades e tarefas). Os logins `*.demo@ligare.noxtecnologias.com.br` e a senha estão em `.demo-users` (chmod 600).

- A faixa de demonstração só pode ser discada na operadora simulada (DialPolicy).
- **Antes de ativar a Directcall e começar a operação real**, apague tudo:
  `docker exec -it $(docker ps -q -f name=infra-app-ligare_app | head -1) php artisan ligare:demo-purge`
  e depois `rm .demo-users`.
- Recriar: `LIGARE_DEMO_PASSWORD=... php artisan db:seed --class=DemoDataSeeder --force` (só com a operadora simulada ativa).

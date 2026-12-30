# Copiar para infra/ci/apps/nox-atendente.sh.
APP_COMPOSE_DIR="stacks/apps/nox-atendente"
APP_GIT_SUBDIR="nox-atendente"
APP_GIT_REMOTE="https://github.com/lucaskaiut/nox-atendente.git"
APP_GIT_BRANCH="${APP_GIT_BRANCH:-main}"
APP_GIT_USE_SSH=0
: "${APP_USE_SWARM:=1}"
: "${APP_SWARM_STACK_NAME:=infra-app-nox-atendente}"
: "${APP_SWARM_COMPOSE_FILE:=docker-stack.yml}"
APP_HTTP_PROBE_SERVICE_HOST="api"
APP_HTTP_PROBE_PATH="/up"
APP_DEPLOY_SUBPATH_GUARD="(api|docker/prod)"
APP_SWARM_FORCE_SERVICE_UPDATE=1
APP_SWARM_FORCE_IMAGE="local/nox-atendente-api:latest"
APP_SWARM_FORCE_SERVICE_ROLES="app worker agent-worker scheduler"

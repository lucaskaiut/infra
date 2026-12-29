APP_COMPOSE_DIR="stacks/apps/falow"
APP_GIT_SUBDIR="falow"
APP_GIT_REMOTE="https://github.com/lucaskaiut/falow.git"
APP_GIT_BRANCH="${APP_GIT_BRANCH:-main}"
APP_GIT_USE_SSH=0
: "${APP_USE_SWARM:=1}"
: "${APP_SWARM_STACK_NAME:=infra-app-falow}"
: "${APP_SWARM_COMPOSE_FILE:=docker-stack.yml}"
if [[ "$APP_USE_SWARM" == "0" ]]; then
  : "${APP_COMPOSE_SCALES:=app=1}"
fi
APP_HTTP_PROBE_URL="https://api.falow.api.br/up"
APP_HTTP_PROBE_PATH="/up"
APP_DEPLOY_SUBPATH_GUARD="api"
APP_SWARM_FORCE_SERVICE_UPDATE=1
APP_SWARM_FORCE_IMAGE="local/falow-api:latest"
APP_SWARM_FORCE_SERVICE_ROLES="app worker scheduler"

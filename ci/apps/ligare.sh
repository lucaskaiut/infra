APP_COMPOSE_DIR="stacks/apps/ligare"
APP_GIT_SUBDIR="ligare"
APP_GIT_REMOTE="https://github.com/lucaskaiut/ligare.git"
APP_GIT_BRANCH="${APP_GIT_BRANCH:-main}"
APP_GIT_USE_SSH=0
: "${APP_USE_SWARM:=1}"
: "${APP_SWARM_STACK_NAME:=infra-app-ligare}"
: "${APP_SWARM_COMPOSE_FILE:=docker-stack.yml}"
APP_HTTP_PROBE_SERVICE_HOST="ligare-api"
APP_HTTP_PROBE_PATH="/up"
APP_SWARM_FORCE_SERVICE_UPDATE=1
APP_SWARM_FORCE_IMAGES="app local/ligare-api:latest
worker local/ligare-api:latest
scheduler local/ligare-api:latest
dialer local/ligare-api:latest
asterisk local/ligare-asterisk:latest"

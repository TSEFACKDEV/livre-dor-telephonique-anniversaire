#!/bin/sh
# Exécuté sur le VPS par le pipeline, dans ~/souffle. Usage : sh deploy.sh <étiquette>
# Si la nouvelle version ne démarre pas, la précédente est remise en place.
set -eu
cd "$(dirname "$0")"
new=$1
old=$(cat .version 2>/dev/null || true)
if SOUFFLE_TAG=$new docker compose up -d --wait --wait-timeout 60; then
  echo "$new" > .version
  echo "Version $new en ligne"
  # Seulement nos propres images, sauf la version en ligne et la précédente.
  docker images souffle --format '{{.Tag}}' | grep -vxF -e "$new" -e "${old:-$new}" | sed 's/^/souffle:/' | xargs -r docker rmi || true
  exit 0
fi
docker compose logs --tail 40 || true
if [ -n "$old" ]; then
  echo "Échec : retour à la version $old"
  SOUFFLE_TAG=$old docker compose up -d --wait --wait-timeout 60
fi
exit 1

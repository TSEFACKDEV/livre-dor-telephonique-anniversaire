#!/bin/sh
# Installé sur le VPS dans /opt/souffle. À la main : sh deploy.sh <étiquette>
# Le pipeline s'y connecte avec une clé qui ne peut lancer que ce script : il envoie
# l'étiquette comme commande et l'image sur l'entrée standard.
# Si la nouvelle version ne démarre pas, la précédente est remise en place.
set -eu
cd "$(dirname "$0")"
new=${1:-${SSH_ORIGINAL_COMMAND:-}}
case $new in ''|*[!0-9a-zA-Z._-]*) echo 'Étiquette invalide' >&2; exit 2 ;; esac
[ $# -gt 0 ] || docker load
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

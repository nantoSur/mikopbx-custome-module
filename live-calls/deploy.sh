#!/bin/sh
# Prepare the Live Calls module for a persistent (bind-mount) deployment.
#
# Usage:
#   ./deploy.sh [container] [theme-dir]
#
# Defaults:
#   container = mikopbx
#   theme-dir = /var/spool/mikopbx/theme
#
# The script:
#   1. copies the controller + view to the host theme directory
#   2. extracts Elements.php and en/Common.php from the container
#   3. patches them with patches/patch.php (inside the container)
#   4. prints the bind-mount lines to add to your docker run / run-container.sh

set -e

CONTAINER="${1:-mikopbx}"
THEME="${2:-/var/spool/mikopbx/theme}"
BASE=/offload/rootfs/usr/www
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

echo "Container : $CONTAINER"
echo "Theme dir : $THEME"

mkdir -p "$THEME/php" "$THEME/livecalls"

# 1. Module source files
cp "$DIR/src/AdminCabinet/Controllers/LiveCallsController.php" "$THEME/php/LiveCallsController.php"
cp "$DIR/src/AdminCabinet/Views/LiveCalls/index.volt" "$THEME/livecalls/index.volt"

# 2. Files that need patching
docker cp "$CONTAINER:$BASE/src/AdminCabinet/Library/Elements.php" "$THEME/php/Elements.php"
docker cp "$CONTAINER:$BASE/src/Common/Messages/en/Common.php" "$THEME/php/Messages-en-Common.php"

# 3. Patch inside the container (it has PHP), then copy the result back
docker cp "$DIR/patches/patch.php" "$CONTAINER:/tmp/live-calls-patch.php"
docker cp "$THEME/php/Elements.php" "$CONTAINER:/tmp/live-calls-Elements.php"
docker cp "$THEME/php/Messages-en-Common.php" "$CONTAINER:/tmp/live-calls-Common.php"
docker exec "$CONTAINER" php /tmp/live-calls-patch.php /tmp/live-calls-Elements.php /tmp/live-calls-Common.php
docker cp "$CONTAINER:/tmp/live-calls-Elements.php" "$THEME/php/Elements.php"
docker cp "$CONTAINER:/tmp/live-calls-Common.php" "$THEME/php/Messages-en-Common.php"
docker exec "$CONTAINER" rm -f /tmp/live-calls-patch.php /tmp/live-calls-Elements.php /tmp/live-calls-Common.php

cat <<EOF

Prepared files:
  $THEME/php/LiveCallsController.php
  $THEME/livecalls/index.volt
  $THEME/php/Elements.php
  $THEME/php/Messages-en-Common.php

Add these mounts to your run-container.sh / docker run command:

  -v $THEME/php/LiveCallsController.php:$BASE/src/AdminCabinet/Controllers/LiveCallsController.php:ro \\
  -v $THEME/livecalls:$BASE/src/AdminCabinet/Views/LiveCalls:ro \\
  -v $THEME/php/Elements.php:$BASE/src/AdminCabinet/Library/Elements.php:ro \\
  -v $THEME/php/Messages-en-Common.php:$BASE/src/Common/Messages/en/Common.php:ro \\

Then recreate the container (bind mounts only apply on create):

  docker rm -f $CONTAINER
  # run your usual docker run / run-container.sh

EOF

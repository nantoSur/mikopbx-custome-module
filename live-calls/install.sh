#!/bin/sh
# Copy the Live Calls controller and view into a running MikoPBX container.
# Usage: ./install.sh [container-name]   (default: mikopbx)
#
# The menu and translation entries are documented in README.md and in patches/.
# They are not applied automatically because they edit files shipped with MikoPBX.

set -e

CONTAINER="${1:-mikopbx}"
BASE=/offload/rootfs/usr/www
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

echo "Installing Live Calls into container: $CONTAINER"

docker exec "$CONTAINER" mkdir -p "$BASE/src/AdminCabinet/Views/LiveCalls"

docker cp "$DIR/src/AdminCabinet/Controllers/LiveCallsController.php" \
    "$CONTAINER:$BASE/src/AdminCabinet/Controllers/LiveCallsController.php"

docker cp "$DIR/src/AdminCabinet/Views/LiveCalls/index.volt" \
    "$CONTAINER:$BASE/src/AdminCabinet/Views/LiveCalls/index.volt"

echo "Files copied."
echo "Next steps:"
echo "  1. Add the menu entry from patches/elements-menu.snippet.txt to Elements.php"
echo "  2. Add the translations from patches/en-Common.additions.php"
echo "  3. docker restart $CONTAINER"

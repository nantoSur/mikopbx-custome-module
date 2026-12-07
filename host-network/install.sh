#!/bin/sh
# Install the Host Network module.
#
# Usage:
#   ./install.sh [container] [theme-dir]
#
# Defaults:
#   container = mikopbx
#   theme-dir = /var/spool/mikopbx/theme
#
# This script installs the host-side systemd helper, prepares the shared
# request directory and copies the PHP controller/view to the host theme dir.
# It does NOT patch Elements.php / en/Common.php automatically: see README.md
# and patches/ for those two one-time edits.

set -e

CONTAINER="${1:-mikopbx}"
THEME="${2:-/var/spool/mikopbx/theme}"
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

if [ "$(id -u)" -ne 0 ]; then
  echo "Run as root (host service + /var/spool paths)."
  exit 1
fi

echo "Container : $CONTAINER"
echo "Theme dir : $THEME"

# --- host helper -----------------------------------------------------------
mkdir -p /var/spool/mikopbx/hostnet /var/backups/mikopbx-net
install -m 700 "$DIR/host/mikopbx-hostnet-apply" /usr/local/sbin/mikopbx-hostnet-apply
install -m 644 "$DIR/host/systemd/mikopbx-hostnet.service" /etc/systemd/system/
install -m 644 "$DIR/host/systemd/mikopbx-hostnet.path" /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now mikopbx-hostnet.path

WWW_UID=$(docker exec "$CONTAINER" id -u www)
chown "$WWW_UID:$WWW_UID" /var/spool/mikopbx/hostnet
chmod 770 /var/spool/mikopbx/hostnet

# --- container files -------------------------------------------------------
mkdir -p "$THEME/php" "$THEME/hostnetwork"
cp "$DIR/src/AdminCabinet/Controllers/HostNetworkController.php" "$THEME/php/HostNetworkController.php"
cp "$DIR/src/AdminCabinet/Views/HostNetwork/index.volt" "$THEME/hostnetwork/index.volt"

cat <<EOF

Host helper installed and enabled.

Prepared files:
  $THEME/php/HostNetworkController.php
  $THEME/hostnetwork/index.volt

Next steps (see README.md):
  1. Patch Elements.php and en/Common.php using patches/.
  2. Add these mounts to run-container.sh / docker run:
       -v /var/spool/mikopbx/hostnet:/hostnet \\
       -v $THEME/php/HostNetworkController.php:/offload/rootfs/usr/www/src/AdminCabinet/Controllers/HostNetworkController.php:ro \\
       -v $THEME/hostnetwork:/offload/rootfs/usr/www/src/AdminCabinet/Views/HostNetwork:ro \\
  3. Recreate the container.
  4. Open Network -> Host IP and use Dry run first.

EOF

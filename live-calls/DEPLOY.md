# Deploying Live Calls

There are two ways to deploy the module. Method **B** is recommended because it
survives MikoPBX container updates/recreation.

Assumptions:

- MikoPBX runs in Docker with the container name `mikopbx`.
- The web application is at `/offload/rootfs/usr/www` inside the container.
- You have shell access to the Docker host and admin access to the web UI.

---

## Method A - Quick deploy (temporary)

Copy the files into the running container and patch the menu/translations.

```bash
# from the repository root
docker exec mikopbx mkdir -p /offload/rootfs/usr/www/src/AdminCabinet/Views/LiveCalls

docker cp live-calls/src/AdminCabinet/Controllers/LiveCallsController.php \
  mikopbx:/offload/rootfs/usr/www/src/AdminCabinet/Controllers/LiveCallsController.php

docker cp live-calls/src/AdminCabinet/Views/LiveCalls/index.volt \
  mikopbx:/offload/rootfs/usr/www/src/AdminCabinet/Views/LiveCalls/index.volt

# patch Elements.php + en/Common.php (idempotent)
docker cp live-calls/patches/patch.php mikopbx:/tmp/live-calls-patch.php
docker cp mikopbx:/offload/rootfs/usr/www/src/AdminCabinet/Library/Elements.php /tmp/Elements.php
docker cp mikopbx:/offload/rootfs/usr/www/src/Common/Messages/en/Common.php /tmp/Common.php
docker cp /tmp/Elements.php mikopbx:/tmp/Elements.php
docker cp /tmp/Common.php mikopbx:/tmp/Common.php
docker exec mikopbx php /tmp/live-calls-patch.php /tmp/Elements.php /tmp/Common.php
docker cp mikopbx:/tmp/Elements.php /tmp/Elements.php
docker cp mikopbx:/tmp/Common.php /tmp/Common.php
docker cp /tmp/Elements.php mikopbx:/offload/rootfs/usr/www/src/AdminCabinet/Library/Elements.php
docker cp /tmp/Common.php mikopbx:/offload/rootfs/usr/www/src/Common/Messages/en/Common.php
docker exec mikopbx rm -f /tmp/live-calls-patch.php /tmp/Elements.php /tmp/Common.php

docker restart mikopbx
```

> Files copied this way are lost if the container is removed/recreated
> (e.g. on a MikoPBX update). Use Method B for production.

---

## Method B - Persistent bind mounts (recommended)

The helper script prepares the patched files on the host and prints the mount
lines to add.

```bash
# from the repository root
chmod +x live-calls/deploy.sh
./live-calls/deploy.sh mikopbx /var/spool/mikopbx/theme
```

The script:

1. Creates `/var/spool/mikopbx/theme/php` and `/var/spool/mikopbx/theme/livecalls`.
2. Copies the controller and view to the host theme directory.
3. Extracts `Elements.php` and `Messages/en/Common.php` from the container.
4. Patches them with `patches/patch.php` (run inside the container, which has PHP).
5. Prints the bind-mount lines.

Add the printed mounts to your `run-container.sh` / `docker run`, for example:

```bash
-v /var/spool/mikopbx/theme/php/LiveCallsController.php:/offload/rootfs/usr/www/src/AdminCabinet/Controllers/LiveCallsController.php:ro \
-v /var/spool/mikopbx/theme/livecalls:/offload/rootfs/usr/www/src/AdminCabinet/Views/LiveCalls:ro \
-v /var/spool/mikopbx/theme/php/Elements.php:/offload/rootfs/usr/www/src/AdminCabinet/Library/Elements.php:ro \
-v /var/spool/mikopbx/theme/php/Messages-en-Common.php:/offload/rootfs/usr/www/src/Common/Messages/en/Common.php:ro \
```

Then recreate the container (bind mounts apply on create):

```bash
docker rm -f mikopbx
sh /var/spool/mikopbx/run-container.sh   # or your usual docker run command
```

---

## Manual patch (without the helper)

If you prefer to edit by hand:

1. Copy `LiveCallsController.php` to `src/AdminCabinet/Controllers/`.
2. Copy `index.volt` to `src/AdminCabinet/Views/LiveCalls/`.
3. In `src/AdminCabinet/Library/Elements.php`:
   - add `use MikoPBX\AdminCabinet\Controllers\LiveCallsController;`
   - add the menu block after `CallDetailRecordsController` (see
     `patches/elements-menu.snippet.txt`).
4. In `src/Common/Messages/en/Common.php` add:
   ```php
   'mm_LiveCalls' => 'Live calls',
   'BreadcrumbLiveCalls' => 'Live calls',
   ```
5. Restart the container.

---

## Verify

```bash
# page should return 200 (login/redirect is fine when not authenticated)
curl -k -o /dev/null -w '%{http_code}\n' https://<pbx>/admin-cabinet/live-calls/index

# data source used by the page
curl -k https://<pbx>/pbxcore/api/v3/pbx-status:getActiveChannels
```

In the web UI:

- **Telephony → Live calls** appears after **Call history**.
- Open the page; the table refreshes every 3 seconds.

---

## Update

```bash
git pull
./live-calls/deploy.sh mikopbx /var/spool/mikopbx/theme
docker restart mikopbx
```

With bind mounts, replacing the host files and restarting is enough.

---

## Uninstall

```bash
# remove the mount flags from run-container.sh / docker run and delete:
rm -f /var/spool/mikopbx/theme/php/LiveCallsController.php
rm -rf /var/spool/mikopbx/theme/livecalls
# restore Elements.php and en/Common.php or remove the added entries
docker rm -f mikopbx
sh /var/spool/mikopbx/run-container.sh
```

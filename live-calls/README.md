# Live Calls

Real-time active calls monitor for **MikoPBX**, available under **Telephony → Live calls**
(`/admin-cabinet/live-calls/index`).

## Features

- Lists all calls currently handled by Asterisk.
- Auto-refresh every 3 seconds.
- Summary cards: **Active calls**, **Talking**, **Ringing**, **Longest**.
- Table columns: **Status**, **Duration**, **From**, **To**, **Channel**, **DID**.
- Manual **Refresh** button.
- Empty state when there are no active calls.
- Uses the built-in REST endpoint `GET /pbxcore/api/v3/pbx-status:getActiveChannels`
  (no extra dependencies, no database changes).

## Requirements

- MikoPBX 2026.x with the admin cabinet.
- Admin access to the web UI.

## Files

```
live-calls/
├── DEPLOY.md
├── README.md
├── deploy.sh
├── install.sh
├── src/
│   └── AdminCabinet/
│       ├── Controllers/LiveCallsController.php
│       └── Views/LiveCalls/index.volt
├── patches/
│   ├── elements-menu.snippet.txt
│   ├── en-Common.additions.php
│   └── patch.php
└── docker/
    └── mount-example.txt
```

## Deployment

See **[DEPLOY.md](DEPLOY.md)** for the complete guide:

- Method A - quick copy into the running container (temporary).
- Method B - persistent bind mounts with `deploy.sh` (recommended).
- Manual patch, verification, update and uninstall steps.

## Installation

Paths below are inside the MikoPBX container. For a standard container the web
application lives under `/offload/rootfs/usr/www`.

### 1. Copy the controller and view

```bash
docker exec mikopbx mkdir -p /offload/rootfs/usr/www/src/AdminCabinet/Views/LiveCalls

docker cp src/AdminCabinet/Controllers/LiveCallsController.php \
  mikopbx:/offload/rootfs/usr/www/src/AdminCabinet/Controllers/LiveCallsController.php

docker cp src/AdminCabinet/Views/LiveCalls/index.volt \
  mikopbx:/offload/rootfs/usr/www/src/AdminCabinet/Views/LiveCalls/index.volt
```

Or simply run:

```bash
./install.sh mikopbx
```

### 2. Add the menu entry

Edit `/offload/rootfs/usr/www/src/AdminCabinet/Library/Elements.php`.

Add the import near the other controller imports:

```php
use MikoPBX\AdminCabinet\Controllers\LiveCallsController;
```

Add this block **after** the `CallDetailRecordsController` entry, inside the
`setup` group (this group is labelled **Telephony** in the UI):

```php
LiveCallsController::class => [
    'caption' => 'mm_LiveCalls',
    'iconclass' => 'phone volume',
    'action' => 'index',
    'param' => '',
    'style' => '',
],
```

See `patches/elements-menu.snippet.txt`.

### 3. Add translations

Edit `/offload/rootfs/usr/www/src/Common/Messages/en/Common.php` and add:

```php
'mm_LiveCalls' => 'Live calls',
'BreadcrumbLiveCalls' => 'Live calls',
```

See `patches/en-Common.additions.php`.

### 4. Restart the container

```bash
docker restart mikopbx
```

Then open **Telephony → Live calls**.

## Persistence (recommended)

If the MikoPBX container is recreated on updates, keep the custom files on the
host and bind-mount them. Example additions to `docker run`:

```text
-v /var/spool/mikopbx/theme/php/LiveCallsController.php:/offload/rootfs/usr/www/src/AdminCabinet/Controllers/LiveCallsController.php:ro
-v /var/spool/mikopbx/theme/livecalls:/offload/rootfs/usr/www/src/AdminCabinet/Views/LiveCalls:ro
```

The menu and translation entries also need to be mounted or re-applied after an
update, because they modify files shipped with MikoPBX:

```text
-v /var/spool/mikopbx/theme/php/Elements.php:/offload/rootfs/usr/www/src/AdminCabinet/Library/Elements.php:ro
-v /var/spool/mikopbx/theme/php/Messages-en-Common.php:/offload/rootfs/usr/www/src/Common/Messages/en/Common.php:ro
```

See `docker/mount-example.txt`.

## Notes

- This is a **read-only monitor**. Listen / Whisper / Barge In / Hangup (as in the
  commercial *Active calls* module) are not implemented yet.
- The REST endpoint is provided by MikoPBX itself; no API keys or extra services
  are required beyond the normal admin session.

## License

The controller and view are provided as-is for MikoPBX (GPLv3 project).

# Host Network (Host IP)

Change the **Armbian host IP** from the MikoPBX admin UI, with a persistent
**fallback virtual IP** (`192.168.168.168/24`) so the PBX is still reachable if
the primary IP is forgotten.

## Why this module exists

In a Docker installation MikoPBX runs with `--net=host`, but its own Network
page intentionally locks IP/subnet/VLAN (`In Docker: ... IP/subnet/VLAN readonly`).
The IP belongs to the Armbian host, not to the container.

This module adds a **Network → Host IP** page. The page writes a request to a
shared directory; a small systemd service on the host applies it with
`netplan`, after validating the values and keeping a backup.

## Architecture

```
MikoPBX admin (PHP)                Armbian host
────────────────────               ──────────────────────────────
HostNetworkController  ──write──▶  /var/spool/mikopbx/hostnet/request.json
        ▲                                   │ systemd path unit
        │                                   ▼
        └──read── /hostnet/response.json   mikopbx-hostnet-apply
                   /hostnet/state.json      (validate + netplan apply)
```

- The container mounts `/var/spool/mikopbx/hostnet` at `/hostnet`.
- The host service runs as root, edits `/etc/netplan/armbian.yaml`, validates
  with `netplan generate`, backs up the file under `/var/backups/mikopbx-net/`,
  then runs `netplan apply`.
- The virtual IP is always kept in the address list.
- `dry-run` validates without writing/applying.

## Files

```
host-network/
├── README.md
├── install.sh
├── host/
│   ├── mikopbx-hostnet-apply
│   └── systemd/
│       ├── mikopbx-hostnet.path
│       └── mikopbx-hostnet.service
├── src/AdminCabinet/
│   ├── Controllers/HostNetworkController.php
│   └── Views/HostNetwork/index.volt
├── patches/
│   ├── elements-menu.snippet.txt
│   └── en-Common.additions.php
└── docker/
    └── mount-example.txt
```

## Requirements

- Armbian/Debian host using **netplan** with `/etc/netplan/armbian.yaml`
  (adjust `NETPLAN` in `mikopbx-hostnet-apply` for other layouts).
- `python3` + `python3-yaml` on the host (`python3 -c "import yaml"`).
- MikoPBX in Docker, container name `mikopbx`, `--net=host`.
- Admin access to the MikoPBX web UI.

## Install

### 1. Host service

```bash
cd host-network

sudo mkdir -p /var/spool/mikopbx/hostnet /var/backups/mikopbx-net
sudo install -m 700 host/mikopbx-hostnet-apply /usr/local/sbin/mikopbx-hostnet-apply
sudo install -m 644 host/systemd/mikopbx-hostnet.service /etc/systemd/system/
sudo install -m 644 host/systemd/mikopbx-hostnet.path /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now mikopbx-hostnet.path

# PHP-FPM inside MikoPBX runs as user www; let it write requests.
WWW_UID=$(docker exec mikopbx id -u www)
sudo chown "$WWW_UID:$WWW_UID" /var/spool/mikopbx/hostnet
sudo chmod 770 /var/spool/mikopbx/hostnet
```

Test the service without touching the network:

```bash
printf '%s' '{"id":"test","action":"status"}' \
  | sudo tee /var/spool/mikopbx/hostnet/request.json >/dev/null
sudo /usr/local/sbin/mikopbx-hostnet-apply
sudo cat /var/spool/mikopbx/hostnet/response.json
```

### 2. Container files

```bash
sudo mkdir -p /var/spool/mikopbx/theme/php /var/spool/mikopbx/theme/hostnetwork

sudo cp src/AdminCabinet/Controllers/HostNetworkController.php \
  /var/spool/mikopbx/theme/php/HostNetworkController.php

sudo cp src/AdminCabinet/Views/HostNetwork/index.volt \
  /var/spool/mikopbx/theme/hostnetwork/index.volt
```

### 3. Menu + translations

In `/offload/rootfs/usr/www/src/AdminCabinet/Library/Elements.php`:

- add `use MikoPBX\AdminCabinet\Controllers\HostNetworkController;`
- add the menu block after `NetworkController` (see
  `patches/elements-menu.snippet.txt`).

In `/offload/rootfs/usr/www/src/Common/Messages/en/Common.php` add:

```php
'mm_HostNetwork' => 'Host IP',
'BreadcrumbHostNetwork' => 'Host IP',
```

See `patches/en-Common.additions.php`.

### 4. Mounts + recreate the container

Add to your `run-container.sh` / `docker run`:

```text
-v /var/spool/mikopbx/hostnet:/hostnet \
-v /var/spool/mikopbx/theme/php/HostNetworkController.php:/offload/rootfs/usr/www/src/AdminCabinet/Controllers/HostNetworkController.php:ro \
-v /var/spool/mikopbx/theme/hostnetwork:/offload/rootfs/usr/www/src/AdminCabinet/Views/HostNetwork:ro \
```

Then recreate (bind mounts only apply on create):

```bash
docker rm -f mikopbx
sh /var/spool/mikopbx/run-container.sh
```

## Use

1. Open **Network → Host IP**.
2. Use **Dry run** first to validate.
3. To change the primary IP, fill the new IP/CIDR + gateway and click
   **Apply host IP**.
4. The web session disconnects. Reconnect at the new IP, or at the virtual IP.
5. **Ensure virtual IP** re-applies/persists `192.168.168.168/24` without
   changing the primary IP.

### Reaching the virtual IP

The client must be on `192.168.168.0/24` (or have a route):

- Windows (admin): add a secondary IP to the adapter, e.g. `192.168.168.10/24`.
- Or add a route while the primary IP still works:
  `route add 192.168.168.0 mask 255.255.255.0 10.10.0.121`
- Linux: `ip addr add 192.168.168.10/24 dev eth0` (or a route).

If the virtual IP is not reachable, allow `192.168.168.0/24` in the MikoPBX
firewall.

## Safety

- Every change backs up netplan to `/var/backups/mikopbx-net/armbian.yaml.*`.
- `netplan generate` runs before `netplan apply`; invalid configs are rejected.
- Gateway must be inside the new address subnet.
- Use **Dry run** and keep console/physical access when changing the primary IP.
- The virtual IP is kept on `eth0` in netplan, so it survives reboots and IP
  changes.

## Uninstall

```bash
sudo systemctl disable --now mikopbx-hostnet.path
sudo rm -f /etc/systemd/system/mikopbx-hostnet.path \
           /etc/systemd/system/mikopbx-hostnet.service \
           /usr/local/sbin/mikopbx-hostnet-apply
sudo systemctl daemon-reload
```

Remove the three mount flags, delete
`/var/spool/mikopbx/theme/php/HostNetworkController.php` and
`/var/spool/mikopbx/theme/hostnetwork/`, revert the menu/translation entries,
then recreate the container.

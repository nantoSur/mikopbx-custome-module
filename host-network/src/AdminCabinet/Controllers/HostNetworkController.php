<?php

namespace MikoPBX\AdminCabinet\Controllers;

/**
 * Host Network settings.
 *
 * The MikoPBX container runs with --net=host, but its root filesystem is
 * separate from the Armbian host. This controller does not change the network
 * itself: it writes a request to /hostnet/request.json, where a small host-side
 * systemd service applies it with netplan. The virtual/fallback IP
 * (default 192.168.168.168/24) is kept on eth0 so the box is still reachable if
 * the primary IP is forgotten.
 */
class HostNetworkController extends BaseController
{
    private const HOSTNET_DIR = '/hostnet';
    private const DEFAULT_VIRTUAL_IP = '192.168.168.168/24';

    public function indexAction(): void
    {
        $this->view->represent = $this->translation->_('mm_HostNetwork');

        $state = $this->readCurrentState();
        $addresses = $state['addresses'] ?? [];

        $this->view->currentAddress = $addresses[0] ?? '';
        $this->view->virtualAddress = $addresses[1] ?? self::DEFAULT_VIRTUAL_IP;
        $this->view->currentGateway = $state['gateway'] ?? '';
        $dns = $state['dns'] ?? [];
        $this->view->currentDns = implode(', ', $dns) !== '' ? implode(', ', $dns) : '8.8.8.8';
        $this->view->defaultVirtualIp = self::DEFAULT_VIRTUAL_IP;

        $last = $this->readLastResponse();
        $this->view->lastStatus = $last['status'] ?? '';
        $this->view->lastMessage = $last['message'] ?? '';
        $this->view->lastTime = $last['timestamp'] ?? '';
    }

    /**
     * Request a primary host IP change.
     */
    public function applyAction(): void
    {
        if (!$this->request->isPost()) {
            $this->response->redirect('host-network/index');
            return;
        }

        $address = trim((string)$this->request->getPost('address', 'string'));
        $gateway = trim((string)$this->request->getPost('gateway', 'string'));
        $dns = trim((string)$this->request->getPost('dns', 'string'));
        $virtualIp = trim((string)$this->request->getPost('virtual_ip', 'string'));
        if ($virtualIp === '') {
            $virtualIp = self::DEFAULT_VIRTUAL_IP;
        }
        $dryRun = (string)$this->request->getPost('dry_run', 'string') === '1';

        if (!$this->isValidCidr($address)) {
            $this->flash->error('IP address must be IPv4/CIDR, for example 10.10.0.121/24.');
            $this->response->redirect('host-network/index');
            return;
        }
        if (!$this->isValidCidr($virtualIp)) {
            $this->flash->error('Virtual IP must be IPv4/CIDR, for example 192.168.168.168/24.');
            $this->response->redirect('host-network/index');
            return;
        }
        if ($gateway !== '' && !filter_var($gateway, FILTER_VALIDATE_IP, FILTER_FLAG_IPV4)) {
            $this->flash->error('Gateway must be a valid IPv4 address.');
            $this->response->redirect('host-network/index');
            return;
        }
        foreach (array_filter(array_map('trim', explode(',', $dns))) as $server) {
            if (!filter_var($server, FILTER_VALIDATE_IP, FILTER_FLAG_IPV4)) {
                $this->flash->error('DNS servers must be a comma-separated list of IPv4 addresses.');
                $this->response->redirect('host-network/index');
                return;
            }
        }

        $request = [
            'id' => bin2hex(random_bytes(8)),
            'action' => $dryRun ? 'dry-run' : 'apply',
            'address' => $address,
            'gateway' => $gateway,
            'dns' => $dns,
            'virtual_ip' => $virtualIp,
        ];

        if (!$this->writeRequest($request)) {
            $this->flash->error('Cannot write the host network request. Check that /hostnet is mounted.');
            $this->response->redirect('host-network/index');
            return;
        }

        if ($dryRun) {
            $this->flash->notice('Validation request sent. Check the last response on this page.');
        } else {
            $this->flash->notice(
                'Host IP change requested. The connection will move to the new address. '
                . 'Use ' . $virtualIp . ' as the fallback address.'
            );
        }
        $this->response->redirect('host-network/index');
    }

    /**
     * Re-apply/persist the fallback virtual IP without changing the primary IP.
     */
    public function virtualIpAction(): void
    {
        if (!$this->request->isPost()) {
            $this->response->redirect('host-network/index');
            return;
        }

        $virtualIp = trim((string)$this->request->getPost('virtual_ip', 'string'));
        if ($virtualIp === '') {
            $virtualIp = self::DEFAULT_VIRTUAL_IP;
        }
        if (!$this->isValidCidr($virtualIp)) {
            $this->flash->error('Virtual IP must be IPv4/CIDR, for example 192.168.168.168/24.');
            $this->response->redirect('host-network/index');
            return;
        }

        $request = [
            'id' => bin2hex(random_bytes(8)),
            'action' => 'virtual-ip',
            'virtual_ip' => $virtualIp,
        ];

        if (!$this->writeRequest($request)) {
            $this->flash->error('Cannot write the host network request. Check that /hostnet is mounted.');
            $this->response->redirect('host-network/index');
            return;
        }

        $this->flash->success('Virtual IP request sent: ' . $virtualIp);
        $this->response->redirect('host-network/index');
    }

    /**
     * Ask the host service to refresh state.json and reload the page.
     */
    public function refreshAction(): void
    {
        if ($this->request->isPost()) {
            $this->writeRequest([
                'id' => bin2hex(random_bytes(8)),
                'action' => 'status',
            ]);
            // Give the systemd path unit a moment to process the request.
            sleep(1);
        }
        $this->response->redirect('host-network/index');
    }

    private function writeRequest(array $request): bool
    {
        $dir = self::HOSTNET_DIR;
        if (!is_dir($dir) || !is_writable($dir)) {
            return false;
        }
        $tmp = $dir . '/request.json.tmp';
        $json = json_encode($request, JSON_UNESCAPED_SLASHES);
        if ($json === false) {
            return false;
        }
        if (file_put_contents($tmp, $json) === false) {
            return false;
        }
        return rename($tmp, $dir . '/request.json');
    }

    private function readLastResponse(): ?array
    {
        return $this->readJson(self::HOSTNET_DIR . '/response.json');
    }

    private function readCurrentState(): array
    {
        $state = $this->readJson(self::HOSTNET_DIR . '/state.json');
        if (is_array($state) && isset($state['addresses'])) {
            return [
                'addresses' => (array)$state['addresses'],
                'gateway' => (string)($state['gateway'] ?? ''),
                'dns' => (array)($state['dns'] ?? []),
            ];
        }

        $last = $this->readLastResponse();
        if (is_array($last) && isset($last['current']) && is_array($last['current'])) {
            return [
                'addresses' => (array)($last['current']['addresses'] ?? []),
                'gateway' => (string)($last['current']['gateway'] ?? ''),
                'dns' => (array)($last['current']['dns'] ?? []),
            ];
        }

        return ['addresses' => [], 'gateway' => '', 'dns' => []];
    }

    private function readJson(string $file): ?array
    {
        if (!is_file($file) || !is_readable($file)) {
            return null;
        }
        $data = json_decode((string)file_get_contents($file), true);
        return is_array($data) ? $data : null;
    }

    private function isValidCidr(string $value): bool
    {
        if (!preg_match('~^(\d{1,3}\.){3}\d{1,3}/\d{1,2}$~', $value)) {
            return false;
        }
        [$ip, $prefix] = explode('/', $value, 2);
        if (!filter_var($ip, FILTER_VALIDATE_IP, FILTER_FLAG_IPV4)) {
            return false;
        }
        $prefix = (int)$prefix;
        return $prefix >= 1 && $prefix <= 32;
    }
}

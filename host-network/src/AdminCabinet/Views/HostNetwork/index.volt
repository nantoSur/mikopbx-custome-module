<div class="ui grid">
    <div class="row">
        <div class="sixteen wide column">
            <h2 class="ui header">
                Host Network
                <div class="sub header">
                    Change the IP address of the Armbian host (eth0). MikoPBX uses host networking,
                    so the web interface follows this address.
                </div>
            </h2>
        </div>
    </div>

    {% if lastMessage %}
    <div class="row">
        <div class="sixteen wide column">
            <div class="ui {% if lastStatus == 'error' %}negative{% elseif lastStatus == 'applied' %}positive{% elseif lastStatus == 'dry-run' %}warning{% else %}info{% endif %} message">
                <div class="header">
                    Last request: {{ lastStatus }}{% if lastTime %} &middot; {{ lastTime }}{% endif %}
                </div>
                <p>{{ lastMessage }}</p>
            </div>
        </div>
    </div>
    {% endif %}

    <div class="row">
        <div class="sixteen wide column">
            <div class="ui segment">
                <h4 class="ui dividing header">Current host network (eth0)</h4>
                <table class="ui very compact unstackable table">
                    <tbody>
                    <tr>
                        <td style="width: 220px;"><strong>Primary IP</strong></td>
                        <td>{{ currentAddress ? currentAddress : '-' }}</td>
                    </tr>
                    <tr>
                        <td><strong>Virtual / fallback IP</strong></td>
                        <td>{{ virtualAddress ? virtualAddress : '-' }}</td>
                    </tr>
                    <tr>
                        <td><strong>Gateway</strong></td>
                        <td>{{ currentGateway ? currentGateway : '-' }}</td>
                    </tr>
                    <tr>
                        <td><strong>DNS</strong></td>
                        <td>{{ currentDns ? currentDns : '-' }}</td>
                    </tr>
                    </tbody>
                </table>
                <form method="post" action="{{ url() }}host-network/refresh">
                    <button class="ui mini basic button" type="submit">
                        <i class="sync icon"></i> Refresh status
                    </button>
                </form>
            </div>
        </div>
    </div>

    <div class="row">
        <div class="eight wide column">
            <div class="ui segment">
                <h4 class="ui dividing header">Change primary IP</h4>
                <form class="ui form" method="post" action="{{ url() }}host-network/apply"
                      onsubmit="return confirm('Changing the host IP will disconnect the current web session. Continue?');">
                    <div class="field">
                        <label>IP address / CIDR</label>
                        <input type="text" name="address" value="{{ currentAddress }}"
                               placeholder="10.10.0.121/24" required>
                    </div>
                    <div class="field">
                        <label>Gateway</label>
                        <input type="text" name="gateway" value="{{ currentGateway }}"
                               placeholder="10.10.0.6">
                    </div>
                    <div class="field">
                        <label>DNS (comma separated)</label>
                        <input type="text" name="dns" value="{{ currentDns }}"
                               placeholder="8.8.8.8, 1.1.1.1">
                    </div>
                    <div class="field">
                        <label>Virtual / fallback IP</label>
                        <input type="text" name="virtual_ip" value="{{ virtualAddress }}"
                               placeholder="192.168.168.168/24">
                    </div>
                    <div class="field">
                        <div class="ui checkbox">
                            <input type="checkbox" name="dry_run" value="1" id="dry_run">
                            <label for="dry_run">Dry run (validate only, do not apply)</label>
                        </div>
                    </div>
                    <button class="ui primary button" type="submit">
                        <i class="save icon"></i> Apply host IP
                    </button>
                </form>
            </div>
        </div>

        <div class="eight wide column">
            <div class="ui segment">
                <h4 class="ui dividing header">Fallback virtual IP</h4>
                <p>
                    The virtual IP stays on <code>eth0</code> together with the primary IP. Use it if the
                    primary IP is forgotten or unreachable.
                </p>
                <form class="ui form" method="post" action="{{ url() }}host-network/virtual-ip">
                    <div class="field">
                        <label>Virtual IP / CIDR</label>
                        <input type="text" name="virtual_ip" value="{{ virtualAddress }}"
                               placeholder="192.168.168.168/24" required>
                    </div>
                    <button class="ui teal button" type="submit">
                        <i class="shield icon"></i> Ensure virtual IP
                    </button>
                </form>
                <div class="ui info message" style="margin-top: 1.5em;">
                    <div class="header">How to reach the virtual IP</div>
                    <p>
                        Your computer must be on the <code>192.168.168.0/24</code> network. Add a secondary
                        IP such as <code>192.168.168.10/24</code> to your network adapter, or add a route:
                    </p>
                    <pre style="white-space: pre-wrap;">route add 192.168.168.0 mask 255.255.255.0 10.10.0.121</pre>
                </div>
            </div>
        </div>
    </div>

    <div class="row">
        <div class="sixteen wide column">
            <div class="ui warning message">
                <div class="header">Before changing the primary IP</div>
                <ul class="list">
                    <li>The current SSH session and the web page will disconnect.</li>
                    <li>Reconnect at the new IP, or at the virtual IP if configured.</li>
                    <li>Use the <strong>Dry run</strong> option first to validate the values.</li>
                    <li>DNS, NAT and external hostname remain available on the MikoPBX Network page.</li>
                </ul>
            </div>
        </div>
    </div>
</div>

<div class="ui grid">
    <div class="row">
        <div class="sixteen wide column">
            <h2 class="ui header">
                Live Calls
                <div class="sub header">
                    Real-time view of the calls Asterisk is handling right now. Refreshes automatically every 3 seconds.
                </div>
            </h2>
        </div>
    </div>

    <div class="row">
        <div class="sixteen wide column">
            <div class="ui four stackable statistics">
                <div class="statistic">
                    <div class="value" id="stat-active">0</div>
                    <div class="label">Active calls</div>
                </div>
                <div class="statistic">
                    <div class="value" id="stat-talking">0</div>
                    <div class="label">Talking</div>
                </div>
                <div class="statistic">
                    <div class="value" id="stat-ringing">0</div>
                    <div class="label">Ringing</div>
                </div>
                <div class="statistic">
                    <div class="value" id="stat-longest">--</div>
                    <div class="label">Longest</div>
                </div>
            </div>
        </div>
    </div>

    <div class="row">
        <div class="sixteen wide column">
            <div class="ui segment">
                <div class="ui top attached label">
                    <i class="phone volume icon"></i>
                    <span id="live-updated">Waiting for data...</span>
                    <div class="ui right floated mini buttons">
                        <button class="ui button" id="live-refresh" type="button">
                            <i class="sync icon"></i> Refresh
                        </button>
                    </div>
                </div>
                <div class="ui hidden divider"></div>

                <table class="ui very compact unstackable selectable table" id="live-calls-table">
                    <thead>
                    <tr>
                        <th style="width: 110px;">Status</th>
                        <th style="width: 100px;">Duration</th>
                        <th>From</th>
                        <th>To</th>
                        <th>Channel</th>
                        <th style="width: 120px;">DID</th>
                    </tr>
                    </thead>
                    <tbody id="live-calls-body"></tbody>
                </table>

                <div class="ui placeholder segment" id="live-calls-empty" style="display: none;">
                    <div class="ui icon header">
                        <i class="phone slash icon"></i>
                        There are no active calls at the moment.
                    </div>
                </div>
            </div>
        </div>
    </div>
</div>

<style>
    #live-calls-body td .live-sub {
        color: #94a3b8;
        font-size: 12px;
    }
    #live-calls-body td .live-chan {
        font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
        font-size: 12px;
        color: #475569;
        word-break: break-all;
    }
    #live-calls-table td,
    #live-calls-table th {
        vertical-align: middle;
    }
</style>

<script>
(function () {
    'use strict';

    var refreshTimer = null;

    function escapeHtml(value) {
        return $('<div>').text(value === null || value === undefined ? '' : String(value)).html();
    }

    function parseDate(value) {
        if (!value) {
            return null;
        }
        var text = String(value).trim();
        if (!text) {
            return null;
        }
        var date = new Date(text.replace(' ', 'T'));
        if (isNaN(date.getTime())) {
            date = new Date(text);
        }
        return isNaN(date.getTime()) ? null : date;
    }

    function formatDuration(seconds) {
        seconds = Math.max(0, Math.floor(seconds));
        var hours = Math.floor(seconds / 3600);
        var minutes = Math.floor((seconds % 3600) / 60);
        var secs = seconds % 60;
        if (hours > 0) {
            return hours + ':' + String(minutes).padStart(2, '0') + ':' + String(secs).padStart(2, '0');
        }
        return String(minutes).padStart(2, '0') + ':' + String(secs).padStart(2, '0');
    }

    function party(name, number) {
        var label = name ? String(name) : '';
        var num = number ? String(number) : '';
        if (label && num) {
            return '<div>' + escapeHtml(label) + '</div><div class="live-sub">&lt;' + escapeHtml(num) + '&gt;</div>';
        }
        return '<div>' + escapeHtml(label || num || '-') + '</div>';
    }

    function render(calls) {
        var now = new Date();
        var talking = 0;
        var ringing = 0;
        var longest = 0;
        var rows = '';
        var $table = $('#live-calls-table');
        var $empty = $('#live-calls-empty');

        if (!calls || typeof calls !== 'object' || calls.length === 0) {
            $table.hide();
            $empty.show();
            $('#stat-active').text('0');
            $('#stat-talking').text('0');
            $('#stat-ringing').text('0');
            $('#stat-longest').text('--');
            $('#live-updated').text('No active calls - updated ' + now.toLocaleTimeString());
            return;
        }

        for (var i = 0; i < calls.length; i++) {
            var call = calls[i] || {};
            var answered = !!(call.answer && String(call.answer).trim() !== '');
            var baseDate = parseDate(call.answer) || parseDate(call.start);
            var duration = baseDate ? (now.getTime() - baseDate.getTime()) / 1000 : 0;
            if (duration > longest) {
                longest = duration;
            }
            if (answered) {
                talking++;
            } else {
                ringing++;
            }

            var statusLabel = answered
                ? '<span class="ui green basic label">Talking</span>'
                : '<span class="ui orange basic label">Ringing</span>';

            var channel = '';
            if (call.src_chan || call.dst_chan) {
                channel = escapeHtml(call.src_chan || '?') + ' &rarr; ' + escapeHtml(call.dst_chan || '?');
            } else {
                channel = '<span class="live-sub">-</span>';
            }

            rows += '<tr>'
                + '<td>' + statusLabel + '</td>'
                + '<td>' + formatDuration(duration) + '</td>'
                + '<td>' + party(call.src_name, call.src_num) + '</td>'
                + '<td>' + party(call.dst_name, call.dst_num) + '</td>'
                + '<td><span class="live-chan">' + channel + '</span></td>'
                + '<td>' + (call.did ? escapeHtml(call.did) : '<span class="live-sub">-</span>') + '</td>'
                + '</tr>';
        }

        $('#live-calls-body').html(rows);
        $empty.hide();
        $table.show();
        $('#stat-active').text(calls.length);
        $('#stat-talking').text(talking);
        $('#stat-ringing').text(ringing);
        $('#stat-longest').text(longest > 0 ? formatDuration(longest) : '--');
        $('#live-updated').text('Updated ' + now.toLocaleTimeString() + ' - auto refresh 3s');
    }

    function refresh() {
        if (typeof PbxStatusAPI === 'undefined') {
            return;
        }
        PbxStatusAPI.getActiveChannels(function (data) {
            render(data);
        });
    }

    function start() {
        if (refreshTimer !== null) {
            window.clearInterval(refreshTimer);
        }
        refresh();
        refreshTimer = window.setInterval(refresh, 3000);
    }

    $(function () {
        $('#live-refresh').on('click', refresh);

        if (typeof PbxStatusAPI !== 'undefined') {
            start();
            return;
        }

        $.getScript(globalRootUrl + 'assets/js/pbx/PbxAPI/pbx-status-api.js', function () {
            start();
        });
    });
})();
</script>

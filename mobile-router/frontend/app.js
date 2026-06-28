// LokiGuard Dashboard JavaScript

const API_BASE = '';

// State
let currentMode = null;
let isConnected = false;

// =============================================================================
// Status Updates
// =============================================================================

async function fetchStatus() {
    try {
        const response = await fetch(`${API_BASE}/api/status`);
        if (!response.ok) throw new Error('Status fetch failed');

        const data = await response.json();
        updateDashboard(data);
    } catch (error) {
        console.error('Failed to fetch status:', error);
        updateDashboard({
            connected: false,
            status: 'disconnected',
            vpn_mode: null,
            exit_node: null,
            public_ip: null,
            device_count: 0,
            portal_required: false
        });
    }
}

function updateDashboard(data) {
    // Update status indicator
    const indicator = document.getElementById('status-indicator');
    const dot = indicator.querySelector('.status-dot');
    const text = indicator.querySelector('.status-text');

    // Remove all status classes
    dot.classList.remove('connected', 'connecting', 'disconnected', 'portal', 'unsecured');

    if (data.portal_required) {
        dot.classList.add('portal');
        text.textContent = 'Portal Mode';
        document.getElementById('portal-alert').style.display = 'block';
    } else if (data.connected && data.vpn_mode) {
        // VPN is active and connected
        dot.classList.add('connected');
        text.textContent = 'VPN Active';
        document.getElementById('portal-alert').style.display = 'none';
    } else if (data.connected && !data.vpn_mode) {
        // Connected to exit node but no VPN tunnel active
        dot.classList.add('unsecured');
        text.textContent = 'Unsecured';
        document.getElementById('portal-alert').style.display = 'none';
    } else if (data.status === 'connecting') {
        dot.classList.add('connecting');
        text.textContent = 'Connecting...';
        document.getElementById('portal-alert').style.display = 'none';
    } else {
        dot.classList.add('disconnected');
        text.textContent = 'Disconnected';
        document.getElementById('portal-alert').style.display = 'none';
    }

    // Update details - show "⚠️ Unsecured" when no VPN mode
    document.getElementById('vpn-mode').textContent =
        data.vpn_mode === 'fast' ? '⚡ Fast (WireGuard)' :
            data.vpn_mode === 'stealth' ? '🥷 Stealth (V2Ray)' :
                data.vpn_mode === 'ghost' ? '👻 Ghost (VLESS+Reality)' : '⚠️ Select a Mode';

    document.getElementById('exit-node').textContent =
        data.exit_node?.name || '--';

    document.getElementById('local-ip').textContent =
        data.local_ip || '--';

    document.getElementById('public-ip').textContent =
        data.public_ip || '--';

    document.getElementById('device-count').textContent =
        data.device_count?.toString() || '0';

    // Update uptime
    if (data.uptime_seconds) {
        const hours = Math.floor(data.uptime_seconds / 3600);
        const minutes = Math.floor((data.uptime_seconds % 3600) / 60);
        document.getElementById('uptime').textContent =
            `Uptime: ${hours}h ${minutes}m`;
    }

    // Update System Info
    if (data.system_info) {
        document.getElementById('sys-temp').textContent = data.system_info.temp || '--';
        document.getElementById('sys-cpu').textContent = data.system_info.cpu || '--';
        document.getElementById('sys-mem').textContent = data.system_info.mem || '--';
        document.getElementById('sys-load').textContent = data.system_info.load || '--';

        // WiFi Status
        const wifiEl = document.getElementById('sys-wifi-ap');
        const wifiStatus = data.wifi_ap || 'unknown';
        wifiEl.textContent = wifiStatus === 'up' ? 'Active' : 'Stopped';
        wifiEl.style.color = wifiStatus === 'up' ? '#00ba7c' : '#ff4d4f';

        // Power/throttle status with color coding
        const powerEl = document.getElementById('sys-power');
        const throttled = data.system_info.throttled || '--';
        powerEl.textContent = throttled;
        powerEl.style.color = throttled === 'OK' ? '#00ba7c' : (throttled === '--' ? '' : '#ff8c00');
    }

    // Update Device List
    renderDevices(data.devices || []);

    // Update mode buttons
    currentMode = data.vpn_mode;
    updateModeButtons();
}

function updateModeButtons() {
    const btnFast = document.getElementById('btn-fast');
    const btnStealth = document.getElementById('btn-stealth');
    const btnGhost = document.getElementById('btn-ghost');
    const sniPicker = document.getElementById('sni-picker');

    btnFast.classList.toggle('active', currentMode === 'fast');
    btnStealth.classList.toggle('active', currentMode === 'stealth');
    btnGhost.classList.toggle('active', currentMode === 'ghost');

    // Show SNI picker only in Ghost mode
    sniPicker.style.display = currentMode === 'ghost' ? 'block' : 'none';
}

function renderDevices(devices) {
    const list = document.getElementById('devices-list');

    if (devices.length === 0) {
        list.innerHTML = '<div class="device-item" style="text-align:center; color:#8b98a5;">No devices connected</div>';
        return;
    }

    list.innerHTML = devices.map(d => `
        <div class="device-item">
            <div class="device-hostname">${d.hostname || 'Unknown Device'}</div>
            <div class="device-ip">${d.ip} <span style="margin: 0 4px">•</span> ${d.mac}</div>
        </div>
    `).join('');
}

function toggleDevices() {
    const list = document.getElementById('devices-list');
    const header = document.querySelector('.devices-header h3');

    if (list.style.display === 'none') {
        list.style.display = 'block';
        header.textContent = 'Hide Devices ▲';
    } else {
        list.style.display = 'none';
        header.textContent = 'Show Devices ▼';
    }
}

// =============================================================================
// Actions
// =============================================================================

async function switchMode(mode) {
    if (mode === currentMode) return;

    try {
        const body = { mode };
        // Include SNI selection for Ghost mode
        if (mode === 'ghost') {
            const sniSelect = document.getElementById('sni-select');
            body.sni = sniSelect.value;
        }

        const response = await fetch(`${API_BASE}/api/mode`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(body)
        });

        if (!response.ok) throw new Error('Mode switch failed');

        // Immediately update UI
        currentMode = mode;
        updateModeButtons();

        // Refresh status after a delay
        setTimeout(fetchStatus, 2000);
    } catch (error) {
        console.error('Failed to switch mode:', error);
        alert('Failed to switch mode. Please try again.');
    }
}

async function updateSni(sni) {
    // Reconnect with new SNI (only meaningful in Ghost mode)
    if (currentMode !== 'ghost') return;

    try {
        const response = await fetch(`${API_BASE}/api/mode`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ mode: 'ghost', sni })
        });

        if (!response.ok) throw new Error('SNI update failed');
        setTimeout(fetchStatus, 2000);
    } catch (error) {
        console.error('Failed to update SNI:', error);
        alert('Failed to update cover website. Please try again.');
    }
}

async function reconnect() {
    try {
        const response = await fetch(`${API_BASE}/api/reconnect`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({})
        });

        if (!response.ok) throw new Error('Reconnect failed');

        // Show connecting state
        const dot = document.querySelector('.status-dot');
        dot.classList.remove('connected', 'disconnected');
        dot.classList.add('connecting');
        document.querySelector('.status-text').textContent = 'Reconnecting...';

        // Refresh status after delay
        setTimeout(fetchStatus, 5000);
    } catch (error) {
        console.error('Failed to reconnect:', error);
        alert('Failed to reconnect. Please try again.');
    }
}

async function restartWifi() {
    if (!confirm('This will restart the WiFi hotspot. You may be disconnected for a moment. Continue?')) {
        return;
    }

    try {
        const response = await fetch(`${API_BASE}/api/wifi/restart`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({})
        });

        if (!response.ok) throw new Error('WiFi restart failed');

        alert('WiFi is restarting. Please reconnect if you lose connection.');

        // Refresh status after delay
        setTimeout(fetchStatus, 5000);
    } catch (error) {
        console.error('Failed to restart WiFi:', error);
        alert('Failed to restart WiFi. Please try again.');
    }
}

async function verifyPortalLogin() {
    try {
        const response = await fetch(`${API_BASE}/api/portal/verify`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({})
        });

        if (!response.ok) throw new Error('Verification failed');

        const data = await response.json();

        if (data.status === 'vpn_enabled') {
            document.getElementById('portal-alert').style.display = 'none';
            fetchStatus();
        } else {
            alert('Internet still not available. Please complete the hotel login and try again.');
        }
    } catch (error) {
        console.error('Portal verification failed:', error);
        alert('Verification failed. Please try again.');
    }
}

// =============================================================================
// Network Diagnostics
// =============================================================================

let speedtestPolling = null;

async function runSpeedtest() {
    const btn = document.getElementById('btn-speedtest');
    const statusEl = document.getElementById('speedtest-status');
    const resultsEl = document.getElementById('speedtest-results');

    btn.disabled = true;
    btn.textContent = '⏳ Running...';
    statusEl.style.display = 'flex';

    try {
        const response = await fetch(`${API_BASE}/api/speedtest`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ type: 'all' })
        });

        if (response.status === 409) {
            alert('A speed test is already running.');
            btn.disabled = false;
            btn.textContent = '🚀 Run Speed Test';
            statusEl.style.display = 'none';
            return;
        }

        // Poll for results
        speedtestPolling = setInterval(async () => {
            const res = await fetch(`${API_BASE}/api/speedtest`);
            const data = await res.json();

            if (!data.running) {
                clearInterval(speedtestPolling);
                speedtestPolling = null;
                btn.disabled = false;
                btn.textContent = '🚀 Run Speed Test';
                statusEl.style.display = 'none';

                if (data.results && data.results.length > 0) {
                    renderSpeedtestResults(data.results[0]);
                    renderHistory(data.results);
                }
            }
        }, 2000);
    } catch (error) {
        console.error('Failed to run speed test:', error);
        btn.disabled = false;
        btn.textContent = '🚀 Run Speed Test';
        statusEl.style.display = 'none';
        alert('Failed to start speed test.');
    }
}

function renderSpeedtestResults(entry) {
    const resultsEl = document.getElementById('speedtest-results');
    resultsEl.style.display = 'block';

    const r = entry.results || {};

    const rawMbps = r.raw?.download_mbps || 0;
    const vpnMbps = r.vpn?.download_mbps || 0;
    const maxSpeed = Math.max(rawMbps, vpnMbps, 1);

    // Speed bars (percentage of max)
    document.getElementById('bar-raw').style.width = `${(rawMbps / maxSpeed) * 100}%`;
    document.getElementById('bar-vpn').style.width = `${(vpnMbps / maxSpeed) * 100}%`;
    
    const rawPing = r.raw?.time_connect ? ` (${Math.round(r.raw.time_connect * 1000)}ms)` : '';
    const vpnPing = r.vpn?.time_connect ? ` (${Math.round(r.vpn.time_connect * 1000)}ms)` : '';
    
    document.getElementById('val-raw').textContent = `${rawMbps} Mbps${rawPing}`;
    document.getElementById('val-vpn').textContent = `${vpnMbps} Mbps${vpnPing}`;

    // Metrics
    const latency = r.latency?.avg_ms;
    document.getElementById('diag-latency').textContent = latency != null ? `${latency} ms` : '--';

    const loss = r.latency?.packet_loss;
    const lossEl = document.getElementById('diag-loss');
    lossEl.textContent = loss != null ? `${loss}%` : '--';
    lossEl.style.color = loss > 0 ? '#ff4d4f' : '#00ba7c';

    const dns = r.dns?.dns_ms;
    document.getElementById('diag-dns').textContent = dns != null ? `${dns} ms` : '--';

    const signal = r.wifi_signal;
    const signalEl = document.getElementById('diag-signal');
    signalEl.textContent = signal && signal !== 'unknown' ? `${signal} dBm` : '--';
}

function renderHistory(results) {
    const tbody = document.querySelector('#diag-history-table tbody');
    tbody.innerHTML = results.map(entry => {
        const r = entry.results || {};
        const time = new Date(entry.timestamp).toLocaleTimeString();
        const mode = r.mode || '--';
        
        const rawSpeed = r.raw?.download_mbps !== undefined ? `${r.raw.download_mbps} Mbps` : '--';
        const vpnSpeed = r.vpn?.download_mbps !== undefined ? `${r.vpn.download_mbps} Mbps` : '--';
        const vpnLat = r.vpn?.time_connect ? ` (${Math.round(r.vpn.time_connect * 1000)}ms)` : '';
        
        const lat = r.latency?.avg_ms ?? '--';

        return `<tr>
            <td>${time}</td>
            <td>${mode}</td>
            <td>${rawSpeed}</td>
            <td>${vpnSpeed}${vpnLat}</td>
            <td>${lat} ms</td>
        </tr>`;
    }).join('');
}

function toggleHistory() {
    const el = document.getElementById('diag-history');
    const header = document.querySelector('.diag-history-header h3');

    if (el.style.display === 'none') {
        el.style.display = 'block';
        header.textContent = 'History ▲';
    } else {
        el.style.display = 'none';
        header.textContent = 'History ▼';
    }
}

// =============================================================================
// Initialize
// =============================================================================

// Fetch version from livez endpoint (returns git SHA)
async function fetchVersion() {
    try {
        const response = await fetch(`${API_BASE}/livez`);
        if (response.ok) {
            const version = await response.text();
            document.getElementById('version').textContent = version.trim() || '--';
        }
    } catch (error) {
        console.error('Failed to fetch version:', error);
    }
}

// Load existing speedtest results on page load
async function loadSpeedtestHistory() {
    try {
        const response = await fetch(`${API_BASE}/api/speedtest`);
        const data = await response.json();

        if (data.results && data.results.length > 0) {
            renderSpeedtestResults(data.results[0]);
            renderHistory(data.results);
        }
    } catch (error) {
        // No history yet — that's fine
    }
}

// Initial fetches
fetchStatus();
fetchVersion();
loadSpeedtestHistory();

// Poll status every 10 seconds (server caches expensive lookups)
setInterval(fetchStatus, 10000);

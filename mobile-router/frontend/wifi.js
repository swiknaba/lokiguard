// LokiGuard WiFi Management JavaScript

const API_BASE = '';

// =============================================================================
// Network List
// =============================================================================

async function fetchNetworks() {
    try {
        const response = await fetch(`${API_BASE}/api/wifi`);
        if (!response.ok) throw new Error('Failed to fetch networks');

        const data = await response.json();
        renderNetworks(data.networks || []);
    } catch (error) {
        console.error('Failed to fetch networks:', error);
        const list = document.getElementById('networks-list');
        list.innerHTML = '<div class="empty-state">Failed to load networks</div>';
    }
}

function renderNetworks(networks) {
    const list = document.getElementById('networks-list');

    if (networks.length === 0) {
        list.innerHTML = '<div class="empty-state">No saved networks. Add one above.</div>';
        return;
    }

    const currentNetwork = networks.find(net => net.is_current);
    const statusBanner = currentNetwork
        ? `<div class="connection-status connected">✅ Connected to <strong>${escapeHtml(currentNetwork.ssid)}</strong></div>`
        : '<div class="connection-status disconnected">⚠️ Not connected to any saved network</div>';

    const networkItems = networks.map(net => {
        const currentBadge = net.is_current
            ? '<span class="badge badge-connected">Connected</span>'
            : '';
        const itemClass = net.is_current ? 'network-item network-current' : 'network-item';

        return `
        <div class="${itemClass}">
            <div class="network-info">
                <div class="network-ssid">${escapeHtml(net.ssid)} ${currentBadge}</div>
                <div class="network-meta">
                    🌐 ${escapeHtml(net.regulatory_domain)}
                    <span style="margin: 0 6px">•</span>
                    Added ${formatDate(net.created_at)}
                </div>
            </div>
            <button class="btn-delete" onclick="deleteNetwork('${net.id}', '${escapeHtml(net.ssid)}')"
                    aria-label="Delete ${escapeHtml(net.ssid)}">
                🗑️
            </button>
        </div>`;
    }).join('');

    list.innerHTML = statusBanner + networkItems;
}

// =============================================================================
// Add Network
// =============================================================================

async function addNetwork(event) {
    event.preventDefault();

    const ssid = document.getElementById('wifi-ssid').value.trim();
    const password = document.getElementById('wifi-password').value || null;
    const regulatoryDomain = document.getElementById('wifi-regdomain').value.trim().toUpperCase() || 'DE';
    const btn = document.getElementById('btn-add-wifi');

    if (!ssid) {
        showToast('SSID is required', 'error');
        return false;
    }

    btn.disabled = true;
    btn.textContent = '⏳ Adding...';

    try {
        const response = await fetch(`${API_BASE}/api/wifi`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
                ssid,
                password,
                regulatory_domain: regulatoryDomain,
            }),
        });

        const data = await response.json();

        if (!response.ok) {
            const detail = data.errors?.[0]?.detail || 'Failed to add network';
            showToast(detail, 'error');
            return false;
        }

        // Clear form and refresh list
        document.getElementById('add-wifi-form').reset();
        document.getElementById('wifi-regdomain').value = 'DE';
        showToast(`Added "${ssid}"`, 'success');
        await fetchNetworks();
    } catch (error) {
        console.error('Failed to add network:', error);
        showToast('Failed to add network', 'error');
    } finally {
        btn.disabled = false;
        btn.textContent = '➕ Add Network';
    }

    return false;
}

// =============================================================================
// Delete Network
// =============================================================================

async function deleteNetwork(id, ssid) {
    if (!confirm(`Delete "${ssid}"? You can re-add it later.`)) return;

    try {
        const response = await fetch(`${API_BASE}/api/wifi/${id}`, {
            method: 'DELETE',
        });

        if (!response.ok) throw new Error('Delete failed');

        showToast(`Deleted "${ssid}"`, 'success');
        await fetchNetworks();
    } catch (error) {
        console.error('Failed to delete network:', error);
        showToast('Failed to delete network', 'error');
    }
}

// =============================================================================
// Apply Config
// =============================================================================

async function applyConfig() {
    const btn = document.getElementById('btn-apply');

    if (!confirm('This will update the WiFi config and reconnect. You may briefly lose connection. Continue?')) {
        return;
    }

    btn.disabled = true;
    btn.textContent = '⏳ Applying...';

    try {
        const response = await fetch(`${API_BASE}/api/wifi/apply`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({}),
        });

        if (!response.ok) throw new Error('Apply failed');

        showToast('Config applied. WiFi reconnecting...', 'success');
    } catch (error) {
        console.error('Failed to apply config:', error);
        showToast('Failed to apply config', 'error');
    } finally {
        btn.disabled = false;
        btn.textContent = '🔄 Apply & Reconnect';
    }
}

// =============================================================================
// Toggle Password Visibility
// =============================================================================

function togglePassword() {
    const input = document.getElementById('wifi-password');
    const btn = document.querySelector('.btn-toggle-pw');
    if (input.type === 'password') {
        input.type = 'text';
        btn.textContent = '🙈';
    } else {
        input.type = 'password';
        btn.textContent = '👁️';
    }
}

// =============================================================================
// Toast Notifications
// =============================================================================

function showToast(message, type = 'info') {
    // Remove existing toast
    const existing = document.querySelector('.toast');
    if (existing) existing.remove();

    const toast = document.createElement('div');
    toast.className = `toast toast-${type}`;
    toast.textContent = message;
    document.body.appendChild(toast);

    // Trigger reflow for animation
    toast.offsetHeight;
    toast.classList.add('toast-visible');

    setTimeout(() => {
        toast.classList.remove('toast-visible');
        setTimeout(() => toast.remove(), 300);
    }, 3000);
}

// =============================================================================
// Helpers
// =============================================================================

function escapeHtml(str) {
    const div = document.createElement('div');
    div.textContent = str;
    return div.innerHTML;
}

function formatDate(dateStr) {
    try {
        const date = new Date(dateStr);
        return date.toLocaleDateString(undefined, { month: 'short', day: 'numeric' });
    } catch {
        return '--';
    }
}

// =============================================================================
// Version
// =============================================================================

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

// =============================================================================
// Initialize
// =============================================================================

fetchNetworks();
fetchVersion();

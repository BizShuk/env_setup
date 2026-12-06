import { WebGLTopologyRenderer } from '/webgl.js';

const elements = {
    canvas: document.getElementById('gl-canvas'),
    hudLabels: document.getElementById('hud-labels'),
    topoSummary: document.getElementById('topo-summary'),
    gpuBadge: document.getElementById('gpu-badge'),
    scanForm: document.getElementById('scan-form'),
    inputCidr: document.getElementById('input-cidr'),
    inputTarget: document.getElementById('input-target'),
    btnRefresh: document.getElementById('btn-refresh'),
    btnFit: document.getElementById('btn-fit'),
    statusToast: document.getElementById('status-toast'),
    drawer: document.getElementById('drawer'),
    drawerRole: document.getElementById('drawer-role'),
    drawerTitle: document.getElementById('drawer-title'),
    drawerSub: document.getElementById('drawer-sub'),
    drawerBody: document.getElementById('drawer-body'),
    btnCloseDrawer: document.getElementById('btn-close-drawer'),
    btnRescan: document.getElementById('btn-rescan'),
    modeButtons: Array.from(document.querySelectorAll('.mode-btn')),
};

const state = {
    graph: null,
    selectedNode: null,
    scanMode: 'fast',
    labelElements: new Map(),
};

function escapeHtml(str) {
    return String(str ?? '')
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;');
}

function showToast(msg, isError = false) {
    if (!msg) {
        elements.statusToast.classList.add('hidden');
        return;
    }
    elements.statusToast.textContent = msg;
    elements.statusToast.classList.toggle('error', isError);
    elements.statusToast.classList.remove('hidden');
}

let renderer;
try {
    renderer = new WebGLTopologyRenderer(elements.canvas, {
        onSelect: (node) => selectNode(node),
        onTransform: () => syncLabels(),
    });
    const gpuLabel = renderer.getGpuInfo();
    if (gpuLabel) {
        elements.gpuBadge.textContent = `WebGL2: ${gpuLabel.slice(0, 36)}`;
    }
} catch (err) {
    showToast(err instanceof Error ? err.message : String(err), true);
}

function buildLabelElements(nodes) {
    elements.hudLabels.innerHTML = '';
    state.labelElements.clear();

    for (const node of nodes) {
        const div = document.createElement('div');
        div.className = 'node-label';
        const sub = node.role === 'public'
            ? 'Public WAN'
            : node.hop != null
                ? `Hop ${node.hop}${node.rtt ? ` · ${node.rtt}` : ''}`
                : node.hostname || node.role.toUpperCase();

        div.innerHTML = `<span class="ip">${escapeHtml(node.ip)}</span><span class="meta">${escapeHtml(sub)}</span>`;
        elements.hudLabels.appendChild(div);
        state.labelElements.set(node.id, div);
    }
    syncLabels();
}

function syncLabels() {
    if (!renderer) return;
    for (const node of renderer.nodes) {
        const el = state.labelElements.get(node.id);
        if (!el) continue;
        const screen = renderer.worldToScreen(node.x, node.y);
        el.style.left = `${screen.x.toFixed(1)}px`;
        el.style.top = `${screen.y.toFixed(1)}px`;
        el.classList.toggle('selected', state.selectedNode?.id === node.id);
    }
}

async function loadTopology(refresh = false) {
    const cidr = elements.inputCidr.value.trim();
    const target = elements.inputTarget.value.trim() || '8.8.8.8';

    elements.btnRefresh.disabled = true;
    showToast(refresh ? 'Re-scanning subnet & lanroute...' : 'Discovering subnet hosts & lanroute...');

    try {
        const params = new URLSearchParams({ target });
        if (cidr) params.set('cidr', cidr);
        if (refresh) params.set('refresh', '1');

        const res = await fetch(`/api/topology?${params.toString()}`);
        const data = await res.json();
        if (!res.ok) throw new Error(data.error || `HTTP ${res.status}`);

        state.graph = data;
        if (!cidr && data.scannedCidr) {
            elements.inputCidr.placeholder = data.scannedCidr;
        }
        const hostCount = data.nodes.filter((n) => n.role === 'host' || n.role === 'local').length;
        const hopCount = data.routeHops.length;
        elements.topoSummary.textContent = `${data.scannedCidr || 'auto'} · ${hostCount} hosts · ${hopCount} private hops -> ${data.publicTarget}`;

        if (renderer) {
            renderer.setGraph(data);
            buildLabelElements(renderer.nodes);
        }
        showToast('');
    } catch (err) {
        showToast(err instanceof Error ? err.message : String(err), true);
    } finally {
        elements.btnRefresh.disabled = false;
    }
}

function renderHostInfo(data) {
    const basicEntries = Object.entries(data.basic || {});
    const ports = data.ports || [];
    const httpTls = data.httpTls || [];
    const whois = data.whois || [];

    const basicHtml = basicEntries.length
        ? `<div class="kv-grid">${basicEntries.map(([k, v]) => `<div class="k">${escapeHtml(k)}</div><div class="v">${escapeHtml(v)}</div>`).join('')}</div>`
        : '<div class="empty-state">No DNS data</div>';

    const arpHtml = data.arp?.length
        ? `<div class="mono-block" style="margin-top:8px">${escapeHtml(data.arp.join('\n'))}</div>`
        : '';

    const pingHtml = data.ping?.length
        ? `<div class="mono-block">${escapeHtml(data.ping.join('\n'))}</div>`
        : '<div class="empty-state">No ping data</div>';

    const portsHtml = ports.length
        ? `<table class="ports-table"><thead><tr><th>Port</th><th>Service</th><th>Version</th></tr></thead><tbody>${ports.map((p) => `<tr><td><span class="port-pill">${escapeHtml(p.port)}</span></td><td>${escapeHtml(p.service)}</td><td>${escapeHtml(p.version || p.reason)}</td></tr>`).join('')}</tbody></table>`
        : '<div class="empty-state">No open TCP/UDP ports found in this scan mode.</div>';

    const osHtml = data.osInfo
        ? `<div class="mono-block" style="margin-top:8px">${escapeHtml(data.osInfo)}</div>`
        : '';

    const httpHtml = httpTls.length
        ? httpTls.map((item) => `
            <div style="margin-bottom:8px">
                <div class="mono-block"><strong>[${escapeHtml(item.scheme)} ${escapeHtml(item.endpoint)}]</strong> ${escapeHtml(item.summary)}</div>
                ${item.cert?.length ? `<div class="mono-block" style="color:#94a3b8;margin-top:3px">${escapeHtml(item.cert.join('\n'))}</div>` : ''}
            </div>`).join('')
        : '';

    const whoisHtml = whois.length
        ? `<div class="card"><h3>Whois Summary</h3><div class="mono-block">${escapeHtml(whois.join('\n'))}</div></div>`
        : '';

    elements.drawerBody.innerHTML = `
        <div class="card">
            <h3>Basic / DNS / ARP</h3>
            ${basicHtml}
            ${arpHtml}
        </div>
        <div class="card">
            <h3>Reachability (Ping)</h3>
            ${pingHtml}
        </div>
        <div class="card">
            <h3>Open Ports &amp; Services (${ports.length})</h3>
            ${portsHtml}
            ${osHtml}
        </div>
        ${httpHtml ? `<div class="card"><h3>HTTP / TLS Info</h3>${httpHtml}</div>` : ''}
        ${whoisHtml}
        <details class="card">
            <summary style="cursor:pointer;font-size:11px;color:#94a3b8;text-transform:uppercase;letter-spacing:0.06em;">Raw hostinfo output</summary>
            <pre class="mono-block" style="margin-top:10px">${escapeHtml(data.raw || '')}</pre>
        </details>
    `;
}

async function fetchHostInfo(node, refresh = false) {
    if (!node) return;
    if (renderer) renderer.setScanning(node.id);
    elements.btnRescan.disabled = true;
    elements.drawerBody.innerHTML = `<div class="empty-state"><span class="spinner"></span>Running hostinfo (${escapeHtml(state.scanMode)}) on ${escapeHtml(node.ip)}...</div>`;

    try {
        const params = new URLSearchParams({
            target: node.ip,
            mode: state.scanMode,
        });
        if (refresh) params.set('refresh', '1');

        const res = await fetch(`/api/hostinfo?${params.toString()}`);
        const data = await res.json();
        if (!res.ok) throw new Error(data.error || `HTTP ${res.status}`);

        if (state.selectedNode?.id === node.id) {
            renderHostInfo(data);
        }
    } catch (err) {
        elements.drawerBody.innerHTML = `<div class="empty-state" style="color:#fecdd3">Scan failed: ${escapeHtml(err instanceof Error ? err.message : String(err))}</div>`;
    } finally {
        if (renderer) renderer.setScanning(null);
        elements.btnRescan.disabled = false;
    }
}

function selectNode(node) {
    state.selectedNode = node;
    syncLabels();

    elements.drawer.classList.remove('hidden');
    elements.drawerRole.textContent = node.role.toUpperCase();
    elements.drawerTitle.textContent = node.ip;
    elements.drawerSub.textContent = [node.hostname, node.subnet, node.rtt].filter(Boolean).join(' · ') || 'Host Inspector';

    requestAnimationFrame(() => renderer?.resize());
    fetchHostInfo(node, false);
}

elements.scanForm.addEventListener('submit', (e) => {
    e.preventDefault();
    loadTopology(true);
});

elements.btnFit.addEventListener('click', () => renderer?.fitToView());

elements.btnCloseDrawer.addEventListener('click', () => {
    elements.drawer.classList.add('hidden');
    state.selectedNode = null;
    renderer?.setSelected(null);
    syncLabels();
    requestAnimationFrame(() => renderer?.resize());
});

elements.btnRescan.addEventListener('click', () => {
    if (state.selectedNode) fetchHostInfo(state.selectedNode, true);
});

for (const btn of elements.modeButtons) {
    btn.addEventListener('click', () => {
        state.scanMode = btn.dataset.mode;
        for (const b of elements.modeButtons) b.classList.toggle('active', b === btn);
        if (state.selectedNode) fetchHostInfo(state.selectedNode, false);
    });
}

loadTopology(false);

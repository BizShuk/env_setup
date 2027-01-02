#!/usr/bin/env node

import http from 'node:http';
import fs from 'node:fs/promises';
import path from 'node:path';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { fileURLToPath } from 'node:url';

const execFileAsync = promisify(execFile);
const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const NETWORK_DIR = path.resolve(__dirname, '..');
const PUBLIC_DIR = path.join(__dirname, 'public');
const LANROUTE_BIN = path.join(NETWORK_DIR, 'lanroute.sh');
const LANHOSTS_BIN = path.join(NETWORK_DIR, 'lanhosts.sh');
const HOSTINFO_BIN = path.join(NETWORK_DIR, 'hostinfo.sh');

const TOPOLOGY_TTL_MS = 5 * 60 * 1000;
const HOSTINFO_TTL_MS = 10 * 60 * 1000;

const MIME_TYPES = {
    '.html': 'text/html; charset=utf-8',
    '.css': 'text/css; charset=utf-8',
    '.js': 'application/javascript; charset=utf-8',
    '.mjs': 'application/javascript; charset=utf-8',
    '.json': 'application/json; charset=utf-8',
    '.svg': 'image/svg+xml',
    '.png': 'image/png',
};

const topologyCache = new Map();
const hostinfoCache = new Map();
const inFlight = new Map();

function parseCliArgs(argv) {
    const config = {
        port: Number(process.env.PORT || 8787),
        host: process.env.HOST || '127.0.0.1',
        defaultTarget: process.env.LANROUTE_TARGET || '8.8.8.8',
        defaultCidr: process.env.LANHOSTS_CIDR || '',
    };

    for (let i = 0; i < argv.length; i += 1) {
        const arg = argv[i];
        if ((arg === '--port' || arg === '-p') && argv[i + 1]) {
            config.port = Number(argv[++i]);
        } else if ((arg === '--host' || arg === '-H') && argv[i + 1]) {
            config.host = argv[++i];
        } else if ((arg === '--target' || arg === '-t') && argv[i + 1]) {
            config.defaultTarget = argv[++i];
        } else if ((arg === '--cidr' || arg === '-c') && argv[i + 1]) {
            config.defaultCidr = argv[++i];
        }
    }
    return config;
}

function isValidTarget(value) {
    if (!value || value.length > 253 || value.startsWith('-')) return false;
    return /^[a-zA-Z0-9.:_-]+$/.test(value);
}

function isValidCidr(value) {
    if (!value) return true;
    if (value.length > 32 || value.startsWith('-')) return false;
    return /^(\d{1,3}\.){3}\d{1,3}(\/\d{1,2})?$/.test(value);
}

async function runScript(scriptPath, args, timeoutMs) {
    const { stdout, stderr } = await execFileAsync('bash', [scriptPath, ...args], {
        timeout: timeoutMs,
        maxBuffer: 4 * 1024 * 1024,
        env: { ...process.env, LC_ALL: 'C.UTF-8' },
    });
    return { stdout: stdout || '', stderr: stderr || '' };
}

function dedupeInFlight(key, fn) {
    if (inFlight.has(key)) return inFlight.get(key);
    const promise = fn().finally(() => inFlight.delete(key));
    inFlight.set(key, promise);
    return promise;
}

export function parseLanrouteOutput(stdout) {
    let localHost = { ip: '127.0.0.1', hostname: 'localhost' };
    const subnets = [];
    const hops = [];
    let currentSubnet = '';

    for (const rawLine of stdout.split('\n')) {
        const line = rawLine.trim();
        const localMatch = line.match(/Local Host\):\s*([0-9.]+)\s*\(([^)]+)\)/);
        if (localMatch) {
            localHost = { ip: localMatch[1], hostname: localMatch[2] };
            continue;
        }
        const subnetMatch = line.match(/Network Subnet Topology\):\s*([0-9./]+)/);
        if (subnetMatch) {
            currentSubnet = subnetMatch[1];
            if (!subnets.includes(currentSubnet)) subnets.push(currentSubnet);
            continue;
        }
        const hopMatch = line.match(/Hop\s+(\d+)\):\s*([0-9.]+)(?:\s*\(([^)]+)\))?/);
        if (hopMatch) {
            hops.push({
                hop: Number(hopMatch[1]),
                ip: hopMatch[2],
                rtt: hopMatch[3] || null,
                subnet: currentSubnet || null,
            });
        }
    }

    return { localHost, subnets, hops };
}

export function parseLanhostsOutput(stdout) {
    let scannedCidr = '';
    const hosts = [];

    for (const rawLine of stdout.split('\n')) {
        const cidrMatch = rawLine.match(/正在掃描網路:\s*([0-9./]+)/);
        if (cidrMatch) {
            scannedCidr = cidrMatch[1];
            continue;
        }
        const hostMatch = rawLine.match(/發現主機:\s*([0-9.]+)\s+名稱:\s*(.+)$/);
        if (hostMatch) {
            const rawName = hostMatch[2].trim();
            const hostname = (rawName === '(未知/Unknown)' || rawName === hostMatch[1]) ? '' : rawName;
            hosts.push({ ip: hostMatch[1], hostname });
        }
    }

    return { scannedCidr, hosts };
}

export function buildTopologyGraph({ localHost, scannedCidr, subnets, hops, hosts, publicTarget }) {
    const nodeMap = new Map();
    const edges = [];

    const ensureNode = (ip, defaults) => {
        if (!nodeMap.has(ip)) {
            nodeMap.set(ip, {
                id: ip,
                ip,
                hostname: defaults.hostname || '',
                role: defaults.role || 'host',
                hop: defaults.hop ?? null,
                rtt: defaults.rtt || null,
                subnet: defaults.subnet || scannedCidr || null,
            });
            return nodeMap.get(ip);
        }
        const existing = nodeMap.get(ip);
        if (!existing.hostname && defaults.hostname) existing.hostname = defaults.hostname;
        if (defaults.role && existing.role === 'host') existing.role = defaults.role;
        if (defaults.hop != null && existing.hop == null) existing.hop = defaults.hop;
        if (defaults.rtt && !existing.rtt) existing.rtt = defaults.rtt;
        if (defaults.subnet && !existing.subnet) existing.subnet = defaults.subnet;
        return existing;
    };

    ensureNode(localHost.ip, {
        hostname: localHost.hostname,
        role: 'local',
        subnet: scannedCidr || subnets[0] || null,
    });

    for (const host of hosts) {
        ensureNode(host.ip, {
            hostname: host.hostname,
            role: host.ip === localHost.ip ? 'local' : 'host',
            subnet: scannedCidr,
        });
    }

    hops.forEach((hop, idx) => {
        ensureNode(hop.ip, {
            role: idx === 0 ? 'gateway' : 'hop',
            hop: hop.hop,
            rtt: hop.rtt,
            subnet: hop.subnet,
        });
    });

    ensureNode(publicTarget, {
        hostname: 'Public Network (WAN)',
        role: 'public',
        subnet: 'Internet',
    });

    const firstGatewayId = hops.length > 0 ? hops[0].ip : publicTarget;
    for (const node of nodeMap.values()) {
        if (node.role === 'local' || node.role === 'host') {
            if (node.id !== firstGatewayId) {
                edges.push({
                    from: node.id,
                    to: firstGatewayId,
                    kind: node.role === 'local' ? 'route' : 'lan',
                    label: node.role === 'local' ? 'egress' : '',
                });
            }
        }
    }

    const routePath = [localHost.ip];
    for (let i = 0; i < hops.length; i += 1) {
        const currentHop = hops[i];
        if (routePath[routePath.length - 1] !== currentHop.ip) {
            routePath.push(currentHop.ip);
        }
        const nextId = i + 1 < hops.length ? hops[i + 1].ip : publicTarget;
        edges.push({
            from: currentHop.ip,
            to: nextId,
            kind: 'route',
            label: currentHop.rtt || `Hop ${currentHop.hop}`,
        });
    }
    if (routePath[routePath.length - 1] !== publicTarget) {
        routePath.push(publicTarget);
    }

    return {
        scannedAt: new Date().toISOString(),
        localHost,
        scannedCidr,
        subnets,
        publicTarget,
        routeHops: hops,
        routePath,
        nodes: Array.from(nodeMap.values()),
        edges,
    };
}

export function parseHostinfoOutput(stdout, target, mode) {
    const sections = {
        basic: {},
        arp: [],
        ping: [],
        ports: [],
        osInfo: '',
        httpTls: [],
        whois: [],
    };

    let currentSection = 0;
    let currentHttpEntry = null;

    for (const rawLine of stdout.split('\n')) {
        const trimmed = rawLine.trim();
        if (!trimmed) continue;

        if (trimmed.startsWith('[1]')) { currentSection = 1; continue; }
        if (trimmed.startsWith('[2]')) { currentSection = 2; continue; }
        if (trimmed.startsWith('[3]')) { currentSection = 3; continue; }
        if (trimmed.startsWith('[4]')) { currentSection = 4; continue; }
        if (trimmed.startsWith('[5]')) { currentSection = 5; continue; }
        if (trimmed.startsWith('掃描完成')) break;

        if (currentSection === 1) {
            const kv = trimmed.match(/^(Target|Resolved IP|Reverse PTR|DNS A Record|DNS AAAA):\s*(.+)$/);
            if (kv) {
                sections.basic[kv[1]] = kv[2];
            } else if (!trimmed.startsWith('ARP / MAC:')) {
                sections.arp.push(trimmed);
            }
        } else if (currentSection === 2) {
            sections.ping.push(trimmed);
        } else if (currentSection === 3) {
            const portLine = trimmed.match(/^(\d+\/(?:tcp|udp))\s+(\S+)\s+(\S+)(?:\s+(syn-ack|conn-refused|no-response|reset|user-set|echo-reply|\S+))?(?:\s+(.*))?$/);
            if (portLine && (portLine[2] === 'open' || portLine[2] === 'open|filtered')) {
                const reasonTokens = ['syn-ack', 'conn-refused', 'no-response', 'reset', 'user-set', 'ttl-exceeded'];
                let reason = portLine[4] || '';
                let version = portLine[5] || '';
                if (reason && !reasonTokens.includes(reason)) {
                    version = version ? `${reason} ${version}` : reason;
                    reason = '';
                }
                sections.ports.push({
                    port: portLine[1],
                    state: portLine[2],
                    service: portLine[3],
                    reason,
                    version: version.trim(),
                });
            } else if (trimmed.startsWith('Service Info:')) {
                sections.osInfo = trimmed.replace(/^Service Info:\s*/, '');
            }
        } else if (currentSection === 4) {
            const httpMatch = trimmed.match(/^\[(https?)\s+([^\]]+)\]\s*(.+)$/);
            if (httpMatch) {
                currentHttpEntry = {
                    scheme: httpMatch[1],
                    endpoint: httpMatch[2],
                    summary: httpMatch[3],
                    cert: [],
                };
                sections.httpTls.push(currentHttpEntry);
            } else if (currentHttpEntry && !trimmed.startsWith('TLS Certificate:')) {
                currentHttpEntry.cert.push(trimmed);
            }
        } else if (currentSection === 5) {
            sections.whois.push(trimmed);
        }
    }

    return {
        target,
        mode,
        scannedAt: new Date().toISOString(),
        ...sections,
        raw: stdout,
    };
}

async function getTopology({ cidr, target, refresh }) {
    const cacheKey = `${cidr}::${target}`;
    const cached = topologyCache.get(cacheKey);
    if (!refresh && cached && Date.now() - cached.ts < TOPOLOGY_TTL_MS) {
        return { ...cached.data, cached: true };
    }

    return dedupeInFlight(`topo:${cacheKey}`, async () => {
        const lanhostsArgs = cidr ? [cidr] : [];
        const [routeRes, hostsRes] = await Promise.all([
            runScript(LANROUTE_BIN, [target], 45000),
            runScript(LANHOSTS_BIN, lanhostsArgs, 60000),
        ]);

        const routeParsed = parseLanrouteOutput(routeRes.stdout);
        const hostsParsed = parseLanhostsOutput(hostsRes.stdout);
        const graph = buildTopologyGraph({
            ...routeParsed,
            ...hostsParsed,
            publicTarget: target,
        });

        topologyCache.set(cacheKey, { ts: Date.now(), data: graph });
        return { ...graph, cached: false };
    });
}

async function getHostInfo({ target, mode, refresh }) {
    const cacheKey = `${target}::${mode}`;
    const cached = hostinfoCache.get(cacheKey);
    if (!refresh && cached && Date.now() - cached.ts < HOSTINFO_TTL_MS) {
        return { ...cached.data, cached: true };
    }

    return dedupeInFlight(`host:${cacheKey}`, async () => {
        const args = [target];
        if (mode === 'fast') args.push('--fast');
        else if (mode === 'all') args.push('--all-ports');

        const timeoutMs = mode === 'all' ? 300000 : 120000;
        const { stdout } = await runScript(HOSTINFO_BIN, args, timeoutMs);
        const parsed = parseHostinfoOutput(stdout, target, mode);

        hostinfoCache.set(cacheKey, { ts: Date.now(), data: parsed });
        return { ...parsed, cached: false };
    });
}

function sendJson(res, statusCode, payload, isHead = false) {
    const body = JSON.stringify(payload);
    res.writeHead(statusCode, {
        'Content-Type': 'application/json; charset=utf-8',
        'Cache-Control': 'no-store',
    });
    res.end(isHead ? undefined : body);
}

async function serveStatic(res, reqPath, isHead = false) {
    const normalized = reqPath === '/' ? '/index.html' : reqPath;
    const safeRel = path.posix.normalize(normalized).replace(/^(\.\.(\/|\\|$))+/, '');
    const filePath = path.resolve(PUBLIC_DIR, `.${safeRel}`);

    if (!filePath.startsWith(PUBLIC_DIR)) {
        sendJson(res, 403, { error: 'Forbidden' }, isHead);
        return;
    }

    try {
        const content = await fs.readFile(filePath);
        const ext = path.extname(filePath);
        res.writeHead(200, {
            'Content-Type': MIME_TYPES[ext] || 'application/octet-stream',
            'Cache-Control': 'no-cache',
        });
        res.end(isHead ? undefined : content);
    } catch (err) {
        if (err && err.code === 'ENOENT') {
            sendJson(res, 404, { error: 'Not Found' }, isHead);
            return;
        }
        sendJson(res, 500, { error: 'Internal Server Error' }, isHead);
    }
}

export function createAppServer(config) {
    return http.createServer(async (req, res) => {
        const reqUrl = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);

        if (req.method !== 'GET' && req.method !== 'HEAD') {
            sendJson(res, 405, { error: 'Method Not Allowed' });
            return;
        }
        const isHead = req.method === 'HEAD';

        try {
            if (reqUrl.pathname === '/api/health') {
                sendJson(res, 200, {
                    ok: true,
                    pid: process.pid,
                    uptimeSec: Math.round(process.uptime()),
                    defaultTarget: config.defaultTarget,
                    defaultCidr: config.defaultCidr,
                }, isHead);
                return;
            }

            if (reqUrl.pathname === '/api/topology') {
                const target = (reqUrl.searchParams.get('target') || config.defaultTarget).trim();
                const cidr = (reqUrl.searchParams.get('cidr') || config.defaultCidr).trim();
                const refresh = reqUrl.searchParams.get('refresh') === '1';

                if (!isValidTarget(target) || !isValidCidr(cidr)) {
                    sendJson(res, 400, { error: 'Invalid target or CIDR format' }, isHead);
                    return;
                }

                const data = await getTopology({ cidr, target, refresh });
                sendJson(res, 200, data, isHead);
                return;
            }

            if (reqUrl.pathname === '/api/hostinfo') {
                const target = (reqUrl.searchParams.get('target') || '').trim();
                const mode = reqUrl.searchParams.get('mode') || 'fast';
                const refresh = reqUrl.searchParams.get('refresh') === '1';

                if (!isValidTarget(target)) {
                    sendJson(res, 400, { error: 'Invalid or missing target' }, isHead);
                    return;
                }
                if (!['fast', 'default', 'all'].includes(mode)) {
                    sendJson(res, 400, { error: 'Invalid scan mode (expected fast, default, or all)' }, isHead);
                    return;
                }

                const data = await getHostInfo({ target, mode, refresh });
                sendJson(res, 200, data, isHead);
                return;
            }

            await serveStatic(res, reqUrl.pathname, isHead);
        } catch (err) {
            const message = err instanceof Error ? err.message : String(err);
            sendJson(res, 500, { error: message });
        }
    });
}

if (process.argv[1] && path.resolve(process.argv[1]) === __filename) {
    const config = parseCliArgs(process.argv.slice(2));
    const server = createAppServer(config);
    server.listen(config.port, config.host, () => {
        console.log(`Network Topology Web listening on http://${config.host}:${config.port}`);
    });
}

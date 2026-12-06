const ROLE_COLORS = {
    local: [0.133, 0.773, 0.369],
    host: [0.220, 0.741, 0.973],
    gateway: [0.961, 0.620, 0.043],
    hop: [0.984, 0.573, 0.235],
    public: [0.659, 0.333, 0.969],
};

const ROLE_RADII = {
    local: 15,
    host: 11,
    gateway: 17,
    hop: 13,
    public: 20,
};

function compileShader(gl, type, source) {
    const shader = gl.createShader(type);
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) {
        const info = gl.getShaderInfoLog(shader);
        gl.deleteShader(shader);
        throw new Error(`WebGL2 shader compile error: ${info}`);
    }
    return shader;
}

function createProgram(gl, vsSource, fsSource) {
    const vs = compileShader(gl, gl.VERTEX_SHADER, vsSource);
    const fs = compileShader(gl, gl.FRAGMENT_SHADER, fsSource);
    const program = gl.createProgram();
    gl.attachShader(program, vs);
    gl.attachShader(program, fs);
    gl.linkProgram(program);
    gl.deleteShader(vs);
    gl.deleteShader(fs);
    if (!gl.getProgramParameter(program, gl.LINK_STATUS)) {
        const info = gl.getProgramInfoLog(program);
        gl.deleteProgram(program);
        throw new Error(`WebGL2 program link error: ${info}`);
    }
    return program;
}

const GRID_VS = `#version 300 es
void main() {
    vec2 pos = vec2(
        (gl_VertexID & 1) == 1 ? 1.0 : -1.0,
        (gl_VertexID & 2) == 2 ? 1.0 : -1.0
    );
    gl_Position = vec4(pos, 0.0, 1.0);
}`;

const GRID_FS = `#version 300 es
precision highp float;
uniform vec2 u_resolution;
uniform vec3 u_cam;
out vec4 outColor;

void main() {
    vec2 screen = vec2(gl_FragCoord.x, u_resolution.y - gl_FragCoord.y);
    vec2 world = (screen - u_resolution * 0.5) / u_cam.z + u_cam.xy;

    float minorStep = 40.0;
    float majorStep = 200.0;
    vec2 minorCoord = abs(fract(world / minorStep - 0.5) - 0.5) / fwidth(world / minorStep);
    vec2 majorCoord = abs(fract(world / majorStep - 0.5) - 0.5) / fwidth(world / majorStep);
    float minorLine = 1.0 - min(min(minorCoord.x, minorCoord.y), 1.0);
    float majorLine = 1.0 - min(min(majorCoord.x, majorCoord.y), 1.0);

    vec3 bg = vec3(0.031, 0.047, 0.078);
    float dist = length(gl_FragCoord.xy / u_resolution - vec2(0.45, 0.5));
    bg += vec3(0.012, 0.030, 0.055) * max(0.0, 1.0 - dist * 1.4);

    vec3 color = mix(bg, vec3(0.085, 0.125, 0.195), minorLine * 0.35);
    color = mix(color, vec3(0.130, 0.195, 0.300), majorLine * 0.55);
    outColor = vec4(color, 1.0);
}`;

const EDGE_VS = `#version 300 es
in vec2 a_pos;
in vec4 a_color;
uniform vec2 u_resolution;
uniform vec3 u_cam;
out vec4 v_color;

void main() {
    vec2 screen = (a_pos - u_cam.xy) * u_cam.z + u_resolution * 0.5;
    vec2 clip = (screen / u_resolution) * 2.0 - 1.0;
    clip.y = -clip.y;
    gl_Position = vec4(clip, 0.0, 1.0);
    v_color = a_color;
}`;

const EDGE_FS = `#version 300 es
precision mediump float;
in vec4 v_color;
out vec4 outColor;
void main() {
    outColor = v_color;
}`;

const PARTICLE_VS = `#version 300 es
in vec2 a_start;
in vec2 a_end;
in vec2 a_meta;
in vec3 a_color;
uniform vec2 u_resolution;
uniform vec3 u_cam;
uniform float u_time;
out vec2 v_uv;
out vec3 v_color;

void main() {
    vec2 corner = vec2(
        (gl_VertexID & 1) == 1 ? 1.0 : -1.0,
        (gl_VertexID & 2) == 2 ? 1.0 : -1.0
    );
    float t = fract(a_meta.x + u_time * a_meta.y);
    vec2 world = mix(a_start, a_end, t);
    vec2 screen = (world - u_cam.xy) * u_cam.z + u_resolution * 0.5 + corner * 6.5;
    vec2 clip = (screen / u_resolution) * 2.0 - 1.0;
    clip.y = -clip.y;
    gl_Position = vec4(clip, 0.0, 1.0);
    v_uv = corner;
    v_color = a_color;
}`;

const PARTICLE_FS = `#version 300 es
precision mediump float;
in vec2 v_uv;
in vec3 v_color;
out vec4 outColor;
void main() {
    float d = length(v_uv);
    float alpha = smoothstep(1.0, 0.0, d);
    outColor = vec4(v_color * 1.25, alpha * alpha * 0.9);
}`;

const NODE_VS = `#version 300 es
in vec2 a_pos;
in float a_radius;
in vec3 a_color;
in float a_state;
uniform vec2 u_resolution;
uniform vec3 u_cam;
out vec2 v_uv;
out vec3 v_color;
out float v_state;
out float v_pxRadius;

void main() {
    vec2 corner = vec2(
        (gl_VertexID & 1) == 1 ? 1.0 : -1.0,
        (gl_VertexID & 2) == 2 ? 1.0 : -1.0
    );
    float pxRadius = max(8.0, a_radius * clamp(u_cam.z, 0.65, 1.8));
    float pad = pxRadius * 2.1;
    vec2 screen = (a_pos - u_cam.xy) * u_cam.z + u_resolution * 0.5 + corner * pad;
    vec2 clip = (screen / u_resolution) * 2.0 - 1.0;
    clip.y = -clip.y;
    gl_Position = vec4(clip, 0.0, 1.0);
    v_uv = corner * 2.1;
    v_color = a_color;
    v_state = a_state;
    v_pxRadius = pxRadius;
}`;

const NODE_FS = `#version 300 es
precision highp float;
in vec2 v_uv;
in vec3 v_color;
in float v_state;
in float v_pxRadius;
uniform float u_time;
out vec4 outColor;

void main() {
    float d = length(v_uv);
    float aa = max(0.03, 1.6 / v_pxRadius);

    float pulse = 0.0;
    if (v_state > 1.5) {
        float wave = fract(u_time * (v_state > 2.5 ? 1.1 : 0.45));
        float ringDist = abs(d - (1.0 + wave * 0.95));
        pulse = (1.0 - smoothstep(0.0, 0.14, ringDist)) * (1.0 - wave) * 0.8;
    }

    float halo = exp(-d * d * 2.1) * (v_state > 0.5 ? 0.55 : 0.28);
    float body = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, d);
    float ring = (1.0 - smoothstep(0.76 - aa, 0.76 + aa, d)) * 0.28;
    float outerRing = (1.0 - smoothstep(0.0, aa * 1.4, abs(d - 0.94))) * (v_state > 0.5 ? 1.0 : 0.7);
    float core = 1.0 - smoothstep(0.32 - aa, 0.32 + aa, d);

    vec3 baseCol = mix(v_color * 0.38, v_color, ring);
    vec3 col = baseCol * body + v_color * (halo + outerRing + pulse) + vec3(0.92, 0.97, 1.0) * core * 0.75;
    float alpha = clamp(body + halo + pulse, 0.0, 1.0);
    if (alpha < 0.01) discard;
    outColor = vec4(col, alpha);
}`;

export function computeLayout(graph) {
    const nodes = graph.nodes.map((n) => ({ ...n, x: 0, y: 0 }));
    const byId = new Map(nodes.map((n) => [n.id, n]));

    const hops = graph.routeHops || [];
    const hasHops = hops.length > 0;
    const stepX = 220;

    if (hasHops) {
        hops.forEach((h, idx) => {
            const node = byId.get(h.ip);
            if (node) {
                node.x = idx * stepX;
                node.y = idx % 2 === 0 ? 0 : -18;
            }
        });
    }

    const publicNode = byId.get(graph.publicTarget);
    if (publicNode) {
        publicNode.x = Math.max(1, hops.length) * stepX;
        publicNode.y = 0;
    }

    const gatewayNode = hasHops ? byId.get(hops[0].ip) : byId.get(graph.publicTarget);
    const gx = gatewayNode ? gatewayNode.x : 0;
    const gy = gatewayNode ? gatewayNode.y : 0;

    const localNode = nodes.find((n) => n.role === 'local' && n.id !== (gatewayNode && gatewayNode.id));
    if (localNode) {
        localNode.x = gx - 210;
        localNode.y = gy - 110;
    }

    const lanHosts = nodes
        .filter((n) => n.role === 'host')
        .sort((a, b) => a.ip.localeCompare(b.ip, undefined, { numeric: true }));

    const perRing = 9;
    lanHosts.forEach((host, idx) => {
        const ring = Math.floor(idx / perRing);
        const indexInRing = idx % perRing;
        const countInRing = Math.min(perRing, lanHosts.length - ring * perRing);
        const radius = 235 + ring * 125;
        const startAngle = Math.PI * 0.62;
        const endAngle = Math.PI * 1.42;
        const t = countInRing === 1 ? 0.5 : indexInRing / (countInRing - 1);
        const angle = startAngle + t * (endAngle - startAngle);
        host.x = gx + Math.cos(angle) * radius;
        host.y = gy + Math.sin(angle) * radius;
    });

    return nodes;
}

export class WebGLTopologyRenderer {
    constructor(canvas, { onSelect, onHover, onTransform }) {
        this.canvas = canvas;
        this.onSelect = onSelect;
        this.onHover = onHover;
        this.onTransform = onTransform;

        const gl = canvas.getContext('webgl2', {
            antialias: true,
            alpha: false,
            powerPreference: 'high-performance',
        });
        if (!gl) {
            throw new Error('WebGL2 is not supported by this browser.');
        }
        this.gl = gl;
        this.cam = { x: 80, y: 0, zoom: 1 };
        this.dpr = window.devicePixelRatio || 1;
        this.nodes = [];
        this.edges = [];
        this.routeSegments = [];
        this.hoveredId = null;
        this.selectedId = null;
        this.scanningId = null;
        this.rafId = 0;

        this.initPrograms();
        this.initBuffers();
        this.bindEvents();
        this.resize();
        this.startLoop();
    }

    initPrograms() {
        const gl = this.gl;
        this.gridProg = createProgram(gl, GRID_VS, GRID_FS);
        this.edgeProg = createProgram(gl, EDGE_VS, EDGE_FS);
        this.particleProg = createProgram(gl, PARTICLE_VS, PARTICLE_FS);
        this.nodeProg = createProgram(gl, NODE_VS, NODE_FS);

        this.emptyVao = gl.createVertexArray();
        this.edgeVao = gl.createVertexArray();
        this.particleVao = gl.createVertexArray();
        this.nodeVao = gl.createVertexArray();
    }

    initBuffers() {
        const gl = this.gl;
        this.edgeBuf = gl.createBuffer();
        this.particleBuf = gl.createBuffer();
        this.nodeBuf = gl.createBuffer();
        this.particleCount = 0;
    }

    bindEvents() {
        let dragging = false;
        let moved = false;
        let lastX = 0;
        let lastY = 0;

        this.canvas.addEventListener('pointerdown', (e) => {
            dragging = true;
            moved = false;
            lastX = e.clientX;
            lastY = e.clientY;
            this.canvas.setPointerCapture(e.pointerId);
            this.canvas.parentElement?.classList.add('dragging');
        });

        this.canvas.addEventListener('pointermove', (e) => {
            const rect = this.canvas.getBoundingClientRect();
            const sx = e.clientX - rect.left;
            const sy = e.clientY - rect.top;

            if (dragging) {
                const dx = e.clientX - lastX;
                const dy = e.clientY - lastY;
                if (Math.hypot(dx, dy) > 3) moved = true;
                lastX = e.clientX;
                lastY = e.clientY;
                this.cam.x -= dx / this.cam.zoom;
                this.cam.y -= dy / this.cam.zoom;
                this.onTransform?.();
                return;
            }

            const hit = this.hitTest(sx, sy);
            const nextHover = hit ? hit.id : null;
            if (nextHover !== this.hoveredId) {
                this.hoveredId = nextHover;
                this.canvas.style.cursor = hit ? 'pointer' : 'grab';
                this.uploadNodes();
                this.uploadEdges();
                this.onHover?.(hit);
            }
        });

        this.canvas.addEventListener('pointerup', (e) => {
            if (!dragging) return;
            dragging = false;
            this.canvas.releasePointerCapture(e.pointerId);
            this.canvas.parentElement?.classList.remove('dragging');
            if (!moved) {
                const rect = this.canvas.getBoundingClientRect();
                const hit = this.hitTest(e.clientX - rect.left, e.clientY - rect.top);
                if (hit) {
                    this.selectedId = hit.id;
                    this.uploadNodes();
                    this.uploadEdges();
                    this.onSelect?.(hit);
                }
            }
        });

        this.canvas.addEventListener('wheel', (e) => {
            e.preventDefault();
            const rect = this.canvas.getBoundingClientRect();
            const sx = e.clientX - rect.left;
            const sy = e.clientY - rect.top;
            const before = this.screenToWorld(sx, sy);

            const factor = Math.exp(-e.deltaY * 0.0012);
            this.cam.zoom = Math.min(3.2, Math.max(0.28, this.cam.zoom * factor));

            const after = this.screenToWorld(sx, sy);
            this.cam.x += before.x - after.x;
            this.cam.y += before.y - after.y;
            this.onTransform?.();
        }, { passive: false });

        window.addEventListener('resize', () => this.resize());
    }

    resize() {
        this.dpr = window.devicePixelRatio || 1;
        const rect = this.canvas.getBoundingClientRect();
        this.cssWidth = Math.max(1, rect.width);
        this.cssHeight = Math.max(1, rect.height);
        this.canvas.width = Math.round(this.cssWidth * this.dpr);
        this.canvas.height = Math.round(this.cssHeight * this.dpr);
        this.gl.viewport(0, 0, this.canvas.width, this.canvas.height);
        this.onTransform?.();
    }

    worldToScreen(wx, wy) {
        return {
            x: (wx - this.cam.x) * this.cam.zoom + this.cssWidth * 0.5,
            y: (wy - this.cam.y) * this.cam.zoom + this.cssHeight * 0.5,
        };
    }

    screenToWorld(sx, sy) {
        return {
            x: (sx - this.cssWidth * 0.5) / this.cam.zoom + this.cam.x,
            y: (sy - this.cssHeight * 0.5) / this.cam.zoom + this.cam.y,
        };
    }

    hitTest(sx, sy) {
        const w = this.screenToWorld(sx, sy);
        const hitScale = 1 / Math.max(0.6, this.cam.zoom);
        for (let i = this.nodes.length - 1; i >= 0; i -= 1) {
            const node = this.nodes[i];
            const r = (ROLE_RADII[node.role] || 12) * 1.45 * hitScale;
            if (Math.hypot(w.x - node.x, w.y - node.y) <= r) {
                return node;
            }
        }
        return null;
    }

    setGraph(graph) {
        this.nodes = computeLayout(graph);
        this.nodeMap = new Map(this.nodes.map((n) => [n.id, n]));
        this.edges = graph.edges || [];

        const pathIds = graph.routePath || [];
        this.routeSegments = [];
        for (let i = 0; i < pathIds.length - 1; i += 1) {
            const a = this.nodeMap.get(pathIds[i]);
            const b = this.nodeMap.get(pathIds[i + 1]);
            if (a && b) this.routeSegments.push([a, b]);
        }

        this.uploadEdges();
        this.uploadParticles();
        this.uploadNodes();
        this.fitToView();
    }

    setSelected(id) {
        this.selectedId = id;
        this.uploadNodes();
        this.uploadEdges();
    }

    setScanning(id) {
        this.scanningId = id;
        this.uploadNodes();
    }

    fitToView() {
        if (this.nodes.length === 0) return;
        let minX = Infinity, maxX = -Infinity, minY = Infinity, maxY = -Infinity;
        for (const n of this.nodes) {
            if (n.x < minX) minX = n.x;
            if (n.x > maxX) maxX = n.x;
            if (n.y < minY) minY = n.y;
            if (n.y > maxY) maxY = n.y;
        }
        const spanX = Math.max(260, maxX - minX + 240);
        const spanY = Math.max(220, maxY - minY + 180);
        this.cam.x = (minX + maxX) * 0.5;
        this.cam.y = (minY + maxY) * 0.5;
        this.cam.zoom = Math.min(1.35, Math.max(0.35, Math.min(this.cssWidth / spanX, this.cssHeight / spanY)));
        this.onTransform?.();
    }

    uploadEdges() {
        const gl = this.gl;
        const data = [];
        const focusId = this.selectedId || this.hoveredId;

        for (const edge of this.edges) {
            const a = this.nodeMap.get(edge.from);
            const b = this.nodeMap.get(edge.to);
            if (!a || !b) continue;

            const isFocused = focusId && (edge.from === focusId || edge.to === focusId);
            let color;
            if (isFocused) {
                color = [0.49, 0.83, 0.99, 0.95];
            } else if (edge.kind === 'route') {
                color = [0.96, 0.62, 0.14, 0.72];
            } else {
                color = [0.35, 0.50, 0.70, 0.34];
            }
            data.push(a.x, a.y, ...color, b.x, b.y, ...color);
        }

        const arr = new Float32Array(data);
        gl.bindVertexArray(this.edgeVao);
        gl.bindBuffer(gl.ARRAY_BUFFER, this.edgeBuf);
        gl.bufferData(gl.ARRAY_BUFFER, arr, gl.DYNAMIC_DRAW);

        const posLoc = gl.getAttribLocation(this.edgeProg, 'a_pos');
        const colLoc = gl.getAttribLocation(this.edgeProg, 'a_color');
        gl.enableVertexAttribArray(posLoc);
        gl.vertexAttribPointer(posLoc, 2, gl.FLOAT, false, 24, 0);
        gl.enableVertexAttribArray(colLoc);
        gl.vertexAttribPointer(colLoc, 4, gl.FLOAT, false, 24, 8);
        this.edgeVertexCount = data.length / 6;
    }

    uploadParticles() {
        const gl = this.gl;
        const data = [];
        const particlesPerSeg = 5;

        for (const [a, b] of this.routeSegments) {
            const color = b.role === 'public' ? [0.659, 0.45, 0.99] : [0.98, 0.72, 0.20];
            for (let i = 0; i < particlesPerSeg; i += 1) {
                data.push(a.x, a.y, b.x, b.y, i / particlesPerSeg, 0.28, ...color);
            }
        }

        this.particleCount = data.length / 9;
        gl.bindVertexArray(this.particleVao);
        gl.bindBuffer(gl.ARRAY_BUFFER, this.particleBuf);
        gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(data), gl.STATIC_DRAW);

        const stride = 36;
        const setupInst = (name, size, offset) => {
            const loc = gl.getAttribLocation(this.particleProg, name);
            gl.enableVertexAttribArray(loc);
            gl.vertexAttribPointer(loc, size, gl.FLOAT, false, stride, offset);
            gl.vertexAttribDivisor(loc, 1);
        };
        setupInst('a_start', 2, 0);
        setupInst('a_end', 2, 8);
        setupInst('a_meta', 2, 16);
        setupInst('a_color', 3, 24);
    }

    uploadNodes() {
        const gl = this.gl;
        const data = [];
        for (const node of this.nodes) {
            const radius = ROLE_RADII[node.role] || 12;
            const color = ROLE_COLORS[node.role] || ROLE_COLORS.host;
            let state = 0;
            if (node.id === this.scanningId) state = 3;
            else if (node.id === this.selectedId) state = 2;
            else if (node.id === this.hoveredId) state = 1;
            data.push(node.x, node.y, radius, ...color, state);
        }

        gl.bindVertexArray(this.nodeVao);
        gl.bindBuffer(gl.ARRAY_BUFFER, this.nodeBuf);
        gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(data), gl.DYNAMIC_DRAW);

        const stride = 28;
        const setupInst = (name, size, offset) => {
            const loc = gl.getAttribLocation(this.nodeProg, name);
            gl.enableVertexAttribArray(loc);
            gl.vertexAttribPointer(loc, size, gl.FLOAT, false, stride, offset);
            gl.vertexAttribDivisor(loc, 1);
        };
        setupInst('a_pos', 2, 0);
        setupInst('a_radius', 1, 8);
        setupInst('a_color', 3, 12);
        setupInst('a_state', 1, 24);
    }

    startLoop() {
        const gl = this.gl;
        const render = (nowMs) => {
            const timeSec = nowMs * 0.001;
            const resW = this.canvas.width;
            const resH = this.canvas.height;
            const camX = this.cam.x;
            const camY = this.cam.y;
            const camZ = this.cam.zoom * this.dpr;

            gl.disable(gl.DEPTH_TEST);
            gl.enable(gl.BLEND);
            gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);

            gl.useProgram(this.gridProg);
            gl.bindVertexArray(this.emptyVao);
            gl.uniform2f(gl.getUniformLocation(this.gridProg, 'u_resolution'), resW, resH);
            gl.uniform3f(gl.getUniformLocation(this.gridProg, 'u_cam'), camX, camY, camZ);
            gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);

            if (this.edgeVertexCount > 0) {
                gl.useProgram(this.edgeProg);
                gl.bindVertexArray(this.edgeVao);
                gl.uniform2f(gl.getUniformLocation(this.edgeProg, 'u_resolution'), resW, resH);
                gl.uniform3f(gl.getUniformLocation(this.edgeProg, 'u_cam'), camX, camY, camZ);
                gl.drawArrays(gl.LINES, 0, this.edgeVertexCount);
            }

            if (this.particleCount > 0) {
                gl.useProgram(this.particleProg);
                gl.bindVertexArray(this.particleVao);
                gl.uniform2f(gl.getUniformLocation(this.particleProg, 'u_resolution'), resW, resH);
                gl.uniform3f(gl.getUniformLocation(this.particleProg, 'u_cam'), camX, camY, camZ);
                gl.uniform1f(gl.getUniformLocation(this.particleProg, 'u_time'), timeSec);
                gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, this.particleCount);
            }

            if (this.nodes.length > 0) {
                gl.useProgram(this.nodeProg);
                gl.bindVertexArray(this.nodeVao);
                gl.uniform2f(gl.getUniformLocation(this.nodeProg, 'u_resolution'), resW, resH);
                gl.uniform3f(gl.getUniformLocation(this.nodeProg, 'u_cam'), camX, camY, camZ);
                gl.uniform1f(gl.getUniformLocation(this.nodeProg, 'u_time'), timeSec);
                gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, this.nodes.length);
            }

            this.rafId = requestAnimationFrame(render);
        };
        this.rafId = requestAnimationFrame(render);
    }

    getGpuInfo() {
        const gl = this.gl;
        const dbg = gl.getExtension('WEBGL_debug_renderer_info');
        if (dbg) {
            return gl.getParameter(dbg.UNMASKED_RENDERER_WEBGL);
        }
        return gl.getParameter(gl.RENDERER);
    }
}

/*
 * Mindmap editor – SVG rendering, HTML5 Canvas for text measuring, minimap and PNG export.
 * Talks to the vibe.d REST API (/api/v1/mindmaps/:id) and listens for live changes via SSE.
 * Details panel: description, assigned persons, link to another map, project, backlinks.
 * Texts come from the server-side i18n catalog (window.MM.t, see app.js).
 */
(() => {
  'use strict';

  // ---------------------------------------------------------------- setup ---
  const app = document.querySelector('.mm-app');
  const mapId = app.dataset.mapId;
  // In the WebView desktop shell downloads are not available: exports are saved by the server.
  const desktopMode = app.dataset.desktop === 'true';
  const API = `/api/v1/mindmaps/${encodeURIComponent(mapId)}`;
  const NS = 'http://www.w3.org/2000/svg';

  const svg = document.getElementById('mm-svg');
  const viewportEl = document.getElementById('mm-viewport');
  const edgesLayer = document.getElementById('mm-edges');
  const nodesLayer = document.getElementById('mm-nodes');
  const editor = document.getElementById('mm-editor');
  const minimap = document.getElementById('mm-minimap');
  const statusEl = document.getElementById('mm-status');
  const titleInput = document.getElementById('mm-title');
  const shapeSelect = document.getElementById('mm-shape');
  const swatchesEl = document.getElementById('mm-swatches');
  const colorDot = document.getElementById('mm-color-dot');
  const branchCheckbox = document.getElementById('mm-color-branch');
  const importInput = document.getElementById('mm-import-file');
  const toastEl = document.getElementById('mm-toast');
  const panel = document.getElementById('mm-panel');
  const panelToggle = document.getElementById('mm-panel-toggle');
  const panelNone = document.getElementById('mm-panel-none');
  const panelNode = document.getElementById('mm-panel-node');
  const panelNodeText = document.getElementById('mm-panel-node-text');
  const descEl = document.getElementById('mm-description');
  const assigneesEl = document.getElementById('mm-assignees');
  const personAddEl = document.getElementById('mm-person-add');
  const linkEl = document.getElementById('mm-link');
  const linkOpenEl = document.getElementById('mm-link-open');
  const projectEl = document.getElementById('mm-project');
  const projectBadge = document.getElementById('mm-project-badge');
  const backlinksEl = document.getElementById('mm-backlinks');

  const t = window.MM ? window.MM.t : (k) => k;
  const personColor = window.MM ? window.MM.personColor : () => '#206bc4';

  const PALETTE = ['#206bc4', '#4263eb', '#ae3ec9', '#d6336c', '#d63939', '#f76707',
    '#f59f00', '#74b816', '#2fb344', '#0ca678', '#17a2b8', '#1d273b'];
  const FONT_FAMILY = 'Inter, -apple-system, "Segoe UI", Roboto, Helvetica, Arial, sans-serif';
  const MAX_TEXT_WIDTH = 240;
  const LINE_HEIGHT = 19;

  const measureCtx = document.createElement('canvas').getContext('2d');

  /** @type {{id:string,title:string,updatedAt:string,nodes:any[]}|null} */
  let map = null;
  let byId = new Map();
  let children = new Map();
  let selectedId = null;
  let view = { x: 0, y: 0, k: 1 };
  let pending = 0;
  let lastError = null;
  let drag = null;      // active node drag / pan
  let editing = null;   // node id being edited
  let renderQueued = false;
  const sizeCache = new Map();
  // reference data for the details panel (loaded from the API)
  const refs = { persons: new Map(), maps: [], projects: [] };
  let descNodeId = null; // node whose description is shown in the panel

  // ------------------------------------------------------------------ api ---
  async function api(method, path = '', body) {
    pending++;
    lastError = null;
    setStatus('saving');
    try {
      const res = await fetch(API + path, {
        method,
        headers: body ? { 'Content-Type': 'application/json' } : {},
        body: body ? JSON.stringify(body) : undefined,
      });
      if (!res.ok) {
        let msg = res.statusText;
        try { msg = (await res.json()).error || msg; } catch (_) { /* ignore */ }
        throw new Error(msg);
      }
      return res.status === 204 ? null : await res.json();
    } catch (e) {
      lastError = e.message;
      throw e;
    } finally {
      pending--;
      setStatus(lastError ? 'error' : pending ? 'saving' : 'saved', lastError);
    }
  }

  async function mutate(method, path, body) {
    try {
      const data = await api(method, path, body);
      if (data && data.nodes) setMap(data);
      return data;
    } catch (e) {
      // reload authoritative state after a failed command
      await reload().catch(() => {});
      return null;
    }
  }

  async function reload() {
    setMap(await api('GET'));
  }

  function setStatus(state, msg) {
    const states = {
      saved: ['bg-green-lt', t('status.saved')],
      saving: ['bg-yellow-lt', t('status.saving')],
      error: ['bg-red-lt', t('status.error', msg || '')],
    };
    const [cls, text] = states[state];
    statusEl.className = 'badge ' + cls;
    statusEl.textContent = text;
  }

  // ---------------------------------------------------------------- model ---
  function setMap(data) {
    map = data;
    byId = new Map(data.nodes.map((n) => [n.id, n]));
    children = new Map();
    for (const n of data.nodes) {
      if (!n.parentId) continue;
      if (!children.has(n.parentId)) children.set(n.parentId, []);
      children.get(n.parentId).push(n);
    }
    if (selectedId && !byId.has(selectedId)) selectedId = null;
    if (document.activeElement !== titleInput) titleInput.value = data.title;
    document.title = data.title + ' · D-Mindmap';
    updateToolbar();
    renderPanel();
    scheduleRender();
  }

  const root = () => map.nodes.find((n) => !n.parentId);
  const kids = (id) => children.get(id) || [];
  const isRoot = (n) => !n.parentId;

  function depth(n) {
    let d = 0;
    while (n.parentId) { n = byId.get(n.parentId); d++; }
    return d;
  }

  function subtree(id) {
    const out = [id];
    for (let i = 0; i < out.length; i++) for (const c of kids(out[i])) out.push(c.id);
    return out;
  }

  function isVisible(n) {
    while (n.parentId) {
      n = byId.get(n.parentId);
      if (n.collapsed) return false;
    }
    return true;
  }

  // ------------------------------------------------------------- geometry ---
  function fontFor(n) {
    const d = depth(n);
    if (d === 0) return { size: 20, weight: 700 };
    if (d === 1) return { size: 16, weight: 600 };
    return { size: 14, weight: 500 };
  }

  /** Word-wraps text using HTML5 canvas text metrics. */
  function layoutText(n) {
    const f = fontFor(n);
    const key = `${n.text}|${f.size}|${f.weight}`;
    if (sizeCache.has(key)) return sizeCache.get(key);
    measureCtx.font = `${f.weight} ${f.size}px ${FONT_FAMILY}`;
    const lines = [];
    for (const paragraph of n.text.split('\n')) {
      let line = '';
      for (const word of paragraph.split(/\s+/)) {
        const candidate = line ? line + ' ' + word : word;
        if (measureCtx.measureText(candidate).width > MAX_TEXT_WIDTH && line) {
          lines.push(line);
          line = word;
        } else {
          line = candidate;
        }
      }
      lines.push(line);
    }
    const textWidth = Math.max(...lines.map((l) => measureCtx.measureText(l).width));
    const padX = f.size >= 16 ? 22 : 16;
    const lh = Math.round(f.size * 1.35) || LINE_HEIGHT;
    const result = {
      lines, font: f, lineHeight: lh,
      w: Math.max(64, Math.ceil(textWidth) + padX * 2),
      h: lines.length * lh + (f.size >= 16 ? 24 : 18),
    };
    sizeCache.set(key, result);
    return result;
  }

  function nodeBox(n) {
    const t = layoutText(n);
    const grow = n.shape === 'ellipse' ? 1.2 : 1;
    return { x: n.x - (t.w * grow) / 2, y: n.y - (t.h * grow) / 2, w: t.w * grow, h: t.h * grow };
  }

  function contentBounds() {
    let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
    for (const n of map.nodes) {
      if (!isVisible(n)) continue;
      const b = nodeBox(n);
      minX = Math.min(minX, b.x); minY = Math.min(minY, b.y);
      maxX = Math.max(maxX, b.x + b.w); maxY = Math.max(maxY, b.y + b.h);
    }
    if (minX === Infinity) return { x: -100, y: -50, w: 200, h: 100 };
    return { x: minX, y: minY, w: maxX - minX, h: maxY - minY };
  }

  const toWorld = (sx, sy) => ({ x: (sx - view.x) / view.k, y: (sy - view.y) / view.k });

  function svgPoint(evt) {
    const r = svg.getBoundingClientRect();
    return { x: evt.clientX - r.left, y: evt.clientY - r.top };
  }

  // ------------------------------------------------------------ rendering ---
  function scheduleRender() {
    if (renderQueued) return;
    renderQueued = true;
    requestAnimationFrame(() => { renderQueued = false; render(); });
  }

  function el(name, attrs = {}, parent) {
    const e = document.createElementNS(NS, name);
    for (const [k, v] of Object.entries(attrs)) e.setAttribute(k, v);
    if (parent) parent.appendChild(e);
    return e;
  }

  function render() {
    if (!map) return;
    applyView();
    edgesLayer.replaceChildren();
    nodesLayer.replaceChildren();

    const visible = map.nodes.filter(isVisible);

    // edges first (below nodes)
    for (const n of visible) {
      if (isRoot(n)) continue;
      const p = byId.get(n.parentId);
      const d = depth(n);
      const mx = (p.x + n.x) / 2;
      el('path', {
        d: `M ${p.x} ${p.y} C ${mx} ${p.y}, ${mx} ${n.y}, ${n.x} ${n.y}`,
        fill: 'none',
        stroke: n.color,
        'stroke-width': Math.max(1.5, 6 - d * 1.3),
        'stroke-linecap': 'round',
        'stroke-opacity': 0.75,
      }, edgesLayer);
    }

    for (const n of visible) renderNode(n);
    renderMinimap();
  }

  function renderNode(n) {
    const t = layoutText(n);
    const d = depth(n);
    const filled = d <= 1;
    const g = el('g', {
      class: 'mm-node' + (n.id === selectedId ? ' is-selected' : '') +
        (drag && drag.dropTarget === n.id ? ' is-drop-target' : ''),
      transform: `translate(${n.x} ${n.y})`,
      'data-id': n.id,
    }, nodesLayer);

    const w = t.w, h = t.h;
    const fill = filled ? n.color : '#ffffff';
    const stroke = n.color;
    let shape;
    if (n.shape === 'ellipse') {
      shape = el('ellipse', { cx: 0, cy: 0, rx: (w * 1.2) / 2, ry: (h * 1.2) / 2 }, g);
    } else {
      const rx = n.shape === 'rectangle' ? 3 : n.shape === 'pill' ? h / 2 : 10;
      shape = el('rect', { x: -w / 2, y: -h / 2, width: w, height: h, rx }, g);
    }
    shape.setAttribute('fill', fill);
    shape.setAttribute('stroke', stroke);
    shape.setAttribute('stroke-width', filled ? 0 : 2);
    shape.setAttribute('filter', 'url(#mm-shadow)');
    shape.classList.add('mm-shape');

    const text = el('text', {
      'text-anchor': 'middle',
      'font-family': FONT_FAMILY,
      'font-size': t.font.size,
      'font-weight': t.font.weight,
      fill: filled ? '#ffffff' : '#1d273b',
    }, g);
    const y0 = -((t.lines.length - 1) * t.lineHeight) / 2;
    t.lines.forEach((line, i) => {
      const span = el('tspan', { x: 0, y: y0 + i * t.lineHeight, 'dominant-baseline': 'central' }, text);
      span.textContent = line;
    });

    if (n.description) {
      const title = el('title', {}, g);
      title.textContent = n.description.length > 500 ? n.description.slice(0, 500) + ' …' : n.description;
    }
    renderIndicators(g, n, w, h);

    const childCount = kids(n.id).length;
    if (childCount > 0 && n.collapsed) {
      const hidden = subtree(n.id).length - 1;
      const bx = (n.shape === 'ellipse' ? w * 0.6 : w / 2) + 4;
      const badge = el('g', { class: 'mm-badge', transform: `translate(${bx} 0)`, 'data-toggle': n.id }, g);
      el('circle', { r: 11, fill: '#ffffff', stroke: n.color, 'stroke-width': 2 }, badge);
      const bt = el('text', {
        'text-anchor': 'middle', 'dominant-baseline': 'central', 'font-size': 11,
        'font-weight': 700, 'font-family': FONT_FAMILY, fill: n.color,
      }, badge);
      bt.textContent = hidden > 99 ? '99+' : String(hidden);
    }
  }

  /** Small markers drawn with plain SVG (no icon font, so they survive PNG/SVG export). */
  function renderIndicators(g, n, w, h) {
    const halfW = (n.shape === 'ellipse' ? w * 0.5 : w / 2) - 4;
    const top = -h / 2 + (n.shape === 'ellipse' ? -2 : 0);
    if (n.description) {
      const m = el('g', { class: 'mm-marker', transform: `translate(${halfW} ${top})` }, g);
      el('circle', { r: 9, fill: '#ffffff', stroke: n.color, 'stroke-width': 1.5 }, m);
      el('path', { d: 'M -4 -3 H 4 M -4 0 H 4 M -4 3 H 1', stroke: n.color, 'stroke-width': 1.5, 'stroke-linecap': 'round' }, m);
    }
    if (n.linkedMindmapId) {
      const target = refs.maps.find((x) => x.id === n.linkedMindmapId);
      const m = el('g', {
        class: 'mm-marker mm-link-marker', transform: `translate(${-halfW} ${top})`,
        'data-open-link': n.linkedMindmapId,
      }, g);
      el('circle', { r: 10, fill: n.color, stroke: '#ffffff', 'stroke-width': 1.5 }, m);
      el('path', { d: 'M -3.5 3.5 L 3.5 -3.5 M -1 -3.5 H 3.5 V 1', fill: 'none', stroke: '#ffffff', 'stroke-width': 1.8, 'stroke-linecap': 'round', 'stroke-linejoin': 'round' }, m);
      const tt = el('title', {}, m);
      tt.textContent = t('openLinked', target ? target.title : t('linkMissing'));
    }
    const ids = n.assigneeIds || [];
    if (ids.length) {
      const shown = ids.slice(0, ids.length > 4 ? 3 : 4);
      const r = 10, step = 17;
      const total = shown.length + (ids.length > shown.length ? 1 : 0);
      let x = -((total - 1) * step) / 2;
      const row = el('g', { class: 'mm-avatars', transform: `translate(0 ${h / 2 + (n.shape === 'ellipse' ? h * 0.1 : 0)})` }, g);
      const names = [];
      for (const id of shown) {
        const p = refs.persons.get(id);
        names.push(p ? p.name : '?');
        const a = el('g', { transform: `translate(${x} 0)` }, row);
        el('circle', { r, fill: personColor(id), stroke: '#ffffff', 'stroke-width': 1.5 }, a);
        const tx = el('text', {
          'text-anchor': 'middle', 'dominant-baseline': 'central', 'font-size': 8.5,
          'font-weight': 700, 'font-family': FONT_FAMILY, fill: '#ffffff',
        }, a);
        tx.textContent = p ? p.initials : '?';
        x += step;
      }
      if (ids.length > shown.length) {
        const a = el('g', { transform: `translate(${x} 0)` }, row);
        el('circle', { r, fill: '#ffffff', stroke: '#9aa0ac', 'stroke-width': 1.5 }, a);
        const tx = el('text', {
          'text-anchor': 'middle', 'dominant-baseline': 'central', 'font-size': 8.5,
          'font-weight': 700, 'font-family': FONT_FAMILY, fill: '#49566c',
        }, a);
        tx.textContent = '+' + (ids.length - shown.length);
        for (const id of ids.slice(shown.length)) { const p = refs.persons.get(id); names.push(p ? p.name : '?'); }
      }
      const tt = el('title', {}, row);
      tt.textContent = names.join(', ');
    }
  }

  function applyView() {
    viewportEl.setAttribute('transform', `translate(${view.x} ${view.y}) scale(${view.k})`);
    if (editing) positionEditor();
  }

  // --------------------------------------------------------------- minimap ---
  const mini = { scale: 1, ox: 0, oy: 0 };

  function renderMinimap() {
    const dpr = window.devicePixelRatio || 1;
    const cw = minimap.clientWidth, ch = minimap.clientHeight;
    if (minimap.width !== cw * dpr) { minimap.width = cw * dpr; minimap.height = ch * dpr; }
    const ctx = minimap.getContext('2d');
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.clearRect(0, 0, cw, ch);

    const rect = svg.getBoundingClientRect();
    const vp = { ...toWorld(0, 0), w: rect.width / view.k, h: rect.height / view.k };
    const b = contentBounds();
    const minX = Math.min(b.x, vp.x), minY = Math.min(b.y, vp.y);
    const maxX = Math.max(b.x + b.w, vp.x + vp.w), maxY = Math.max(b.y + b.h, vp.y + vp.h);
    const pad = 8;
    mini.scale = Math.min((cw - pad * 2) / (maxX - minX), (ch - pad * 2) / (maxY - minY));
    mini.ox = pad - minX * mini.scale + ((cw - pad * 2) - (maxX - minX) * mini.scale) / 2;
    mini.oy = pad - minY * mini.scale + ((ch - pad * 2) - (maxY - minY) * mini.scale) / 2;
    const mx = (x) => x * mini.scale + mini.ox;
    const my = (y) => y * mini.scale + mini.oy;

    ctx.lineWidth = 1;
    for (const n of map.nodes) {
      if (isRoot(n) || !isVisible(n)) continue;
      const p = byId.get(n.parentId);
      ctx.strokeStyle = n.color + '99';
      ctx.beginPath();
      ctx.moveTo(mx(p.x), my(p.y));
      ctx.lineTo(mx(n.x), my(n.y));
      ctx.stroke();
    }
    for (const n of map.nodes) {
      if (!isVisible(n)) continue;
      const nb = nodeBox(n);
      ctx.fillStyle = n.id === selectedId ? '#f59f00' : n.color;
      ctx.fillRect(mx(nb.x), my(nb.y), Math.max(2, nb.w * mini.scale), Math.max(2, nb.h * mini.scale));
    }
    ctx.strokeStyle = '#206bc4';
    ctx.lineWidth = 1.5;
    ctx.strokeRect(mx(vp.x), my(vp.y), vp.w * mini.scale, vp.h * mini.scale);
  }

  function minimapJump(evt) {
    const r = minimap.getBoundingClientRect();
    const wx = (evt.clientX - r.left - mini.ox) / mini.scale;
    const wy = (evt.clientY - r.top - mini.oy) / mini.scale;
    centerOn(wx, wy);
  }

  minimap.addEventListener('pointerdown', (e) => {
    e.stopPropagation();
    minimap.setPointerCapture(e.pointerId);
    minimapJump(e);
    const move = (ev) => minimapJump(ev);
    minimap.addEventListener('pointermove', move);
    minimap.addEventListener('pointerup', () => minimap.removeEventListener('pointermove', move), { once: true });
  });

  // ------------------------------------------------------------- viewport ---
  function centerOn(wx, wy) {
    const r = svg.getBoundingClientRect();
    view.x = r.width / 2 - wx * view.k;
    view.y = r.height / 2 - wy * view.k;
    scheduleRender();
  }

  function zoomAt(sx, sy, factor) {
    const k = Math.min(3, Math.max(0.15, view.k * factor));
    view.x = sx - ((sx - view.x) * k) / view.k;
    view.y = sy - ((sy - view.y) * k) / view.k;
    view.k = k;
    scheduleRender();
  }

  function zoomToFit() {
    const r = svg.getBoundingClientRect();
    const b = contentBounds();
    const pad = 80;
    view.k = Math.min(1.4, Math.max(0.15, Math.min((r.width - pad) / b.w, (r.height - pad) / b.h)));
    centerOn(b.x + b.w / 2, b.y + b.h / 2);
  }

  function ensureVisible(n) {
    const r = svg.getBoundingClientRect();
    const sx = view.x + n.x * view.k, sy = view.y + n.y * view.k;
    const m = 80;
    if (sx < m || sy < m || sx > r.width - m || sy > r.height - m) centerOn(n.x, n.y);
  }

  svg.addEventListener('wheel', (e) => {
    e.preventDefault();
    const p = svgPoint(e);
    if (e.ctrlKey || !e.shiftKey) zoomAt(p.x, p.y, Math.exp(-e.deltaY * (e.ctrlKey ? 0.01 : 0.0015)));
    else { view.x -= e.deltaY; scheduleRender(); }
  }, { passive: false });

  // ----------------------------------------------------- pointer handling ---
  function nodeAt(target) {
    const g = target.closest && target.closest('.mm-node');
    return g ? byId.get(g.dataset.id) : null;
  }

  function hitTest(world, exclude) {
    for (let i = map.nodes.length - 1; i >= 0; i--) {
      const n = map.nodes[i];
      if (exclude.has(n.id) || !isVisible(n)) continue;
      const b = nodeBox(n);
      if (world.x >= b.x && world.x <= b.x + b.w && world.y >= b.y && world.y <= b.y + b.h) return n;
    }
    return null;
  }

  svg.addEventListener('pointerdown', (e) => {
    if (e.button !== 0 || !map) return;
    if (editing) commitEdit();
    const toggle = e.target.closest && e.target.closest('[data-toggle]');
    if (toggle) { toggleCollapse(toggle.dataset.toggle); return; }
    const link = e.target.closest && e.target.closest('[data-open-link]');
    if (link) { openMap(link.dataset.openLink); return; }

    const p = svgPoint(e);
    const n = nodeAt(e.target);
    svg.setPointerCapture(e.pointerId);
    if (n) {
      select(n.id);
      const ids = subtree(n.id);
      drag = {
        kind: 'node', id: n.id, start: p, moved: false, dropTarget: null,
        ids: new Set(ids),
        origin: new Map(ids.map((id) => [id, { x: byId.get(id).x, y: byId.get(id).y }])),
      };
    } else {
      drag = { kind: 'pan', start: p, view: { ...view }, moved: false };
      svg.classList.add('is-panning');
    }
  });

  svg.addEventListener('pointermove', (e) => {
    if (!drag) return;
    const p = svgPoint(e);
    const dx = p.x - drag.start.x, dy = p.y - drag.start.y;
    if (!drag.moved && Math.hypot(dx, dy) < 3) return;
    drag.moved = true;
    if (drag.kind === 'pan') {
      view.x = drag.view.x + dx;
      view.y = drag.view.y + dy;
    } else {
      for (const [id, o] of drag.origin) {
        const n = byId.get(id);
        n.x = o.x + dx / view.k;
        n.y = o.y + dy / view.k;
      }
      const target = e.shiftKey ? hitTest(toWorld(p.x, p.y), drag.ids) : null;
      drag.dropTarget = target ? target.id : null;
    }
    scheduleRender();
  });

  async function endDrag() {
    if (!drag) return;
    const d = drag;
    drag = null;
    svg.classList.remove('is-panning');
    if (d.kind !== 'node' || !d.moved) { scheduleRender(); return; }

    // capture the dragged positions first: a reparent response replaces the local state
    const moves = [...d.ids].map((id) => {
      const n = byId.get(id);
      return { nodeId: id, x: Math.round(n.x), y: Math.round(n.y) };
    });
    const moved = byId.get(d.id);
    if (d.dropTarget && d.dropTarget !== moved.parentId) {
      await mutate('POST', `/nodes/${d.id}/reparent`, { parentId: d.dropTarget });
    }
    await mutate('POST', '/moves', { moves });
  }

  svg.addEventListener('pointerup', endDrag);
  svg.addEventListener('pointercancel', endDrag);

  svg.addEventListener('dblclick', (e) => {
    const n = nodeAt(e.target);
    if (n) { startEdit(n.id); return; }
    // double click on the background: new child of the selection (or root) at that point
    const w = toWorld(svgPoint(e).x, svgPoint(e).y);
    addNode(selectedId ? byId.get(selectedId) : root(), { x: Math.round(w.x), y: Math.round(w.y) });
  });

  // ------------------------------------------------------------- commands ---
  function select(id) {
    selectedId = id;
    updateToolbar();
    renderPanel();
    scheduleRender();
  }

  function childPosition(parent) {
    const siblings = kids(parent.id);
    const i = siblings.length;
    if (isRoot(parent)) {
      const angle = -Math.PI / 2 + i * 2.39996; // golden angle → even spread
      return { x: Math.round(parent.x + 260 * Math.cos(angle)), y: Math.round(parent.y + 180 * Math.sin(angle)) };
    }
    const gp = byId.get(parent.parentId);
    let dx = parent.x - gp.x, dy = parent.y - gp.y;
    const len = Math.hypot(dx, dy) || 1;
    dx /= len; dy /= len;
    const horizontal = Math.abs(dx) >= Math.abs(dy);
    const base = horizontal
      ? { x: parent.x + Math.sign(dx || 1) * 230, y: parent.y }
      : { x: parent.x, y: parent.y + Math.sign(dy || 1) * 120 };
    const offset = (i % 2 ? -1 : 1) * Math.ceil(i / 2) * (horizontal ? 56 : 200);
    return horizontal
      ? { x: Math.round(base.x), y: Math.round(base.y + offset) }
      : { x: Math.round(base.x + offset), y: Math.round(base.y) };
  }

  async function addNode(parent, pos) {
    if (!parent) return;
    const before = new Set(byId.keys());
    const p = pos || childPosition(parent);
    const data = await mutate('POST', '/nodes', { parentId: parent.id, text: t('newIdea'), x: p.x, y: p.y });
    if (!data) return;
    const created = data.nodes.find((n) => !before.has(n.id));
    if (created) {
      select(created.id);
      ensureVisible(created);
      requestAnimationFrame(() => startEdit(created.id, true));
    }
  }

  const addChild = () => addNode(selectedId ? byId.get(selectedId) : root());

  function addSibling() {
    const n = selectedId && byId.get(selectedId);
    if (!n || isRoot(n)) return addChild();
    return addNode(byId.get(n.parentId));
  }

  async function deleteSelected() {
    const n = selectedId && byId.get(selectedId);
    if (!n || isRoot(n)) return;
    const count = subtree(n.id).length;
    if (count > 1 && !confirm(t('confirmDeleteSubtree', n.text, count - 1))) return;
    const parentId = n.parentId;
    await mutate('DELETE', `/nodes/${n.id}`);
    select(parentId);
  }

  function toggleCollapse(id) {
    const n = byId.get(id || selectedId);
    if (!n || kids(n.id).length === 0) return;
    if (!n.collapsed && selectedId && subtree(n.id).includes(selectedId) && selectedId !== n.id) select(n.id);
    mutate('PATCH', `/nodes/${n.id}`, { collapsed: !n.collapsed });
  }

  function setColor(color) {
    const n = selectedId && byId.get(selectedId);
    if (!n) return;
    mutate('PATCH', `/nodes/${n.id}`, { color, colorWholeBranch: branchCheckbox.checked });
  }

  function setShape(shape) {
    const n = selectedId && byId.get(selectedId);
    if (!n) return;
    mutate('PATCH', `/nodes/${n.id}`, { shape });
  }

  async function applyLayout(kind) {
    await mutate('POST', '/layout', { kind });
    zoomToFit();
  }

  function navigate(key) {
    const n = selectedId && byId.get(selectedId);
    if (!n) { select(root().id); return; }
    let target = null;
    if (key === 'ArrowLeft' || key === 'ArrowRight') {
      // move towards / away from the root depending on the side of the node
      const outward = (key === 'ArrowRight') === (n.x >= root().x);
      if (outward && !n.collapsed) {
        const candidates = kids(n.id).filter((c) => isRoot(n) ? (key === 'ArrowRight' ? c.x >= n.x : c.x < n.x) : true);
        target = nearest(n, candidates);
      } else if (!isRoot(n)) target = byId.get(n.parentId);
    } else if (!isRoot(n)) {
      const sibs = kids(n.parentId).filter((s) => (key === 'ArrowUp' ? s.y < n.y : s.y > n.y));
      target = nearest(n, sibs);
    }
    if (target) { select(target.id); ensureVisible(target); }
  }

  function nearest(n, list) {
    let best = null, bestD = Infinity;
    for (const c of list) {
      const d = Math.hypot(c.x - n.x, c.y - n.y);
      if (d < bestD) { best = c; bestD = d; }
    }
    return best;
  }

  // -------------------------------------------------------- inline editor ---
  function startEdit(id, selectAll = true) {
    const n = byId.get(id);
    if (!n) return;
    editing = id;
    editor.value = n.text;
    editor.hidden = false;
    positionEditor();
    editor.focus();
    if (selectAll) editor.select();
  }

  function positionEditor() {
    const n = byId.get(editing);
    if (!n) return;
    const t = layoutText(n);
    const w = Math.max(180, t.w * view.k + 40);
    editor.style.left = `${view.x + n.x * view.k - w / 2}px`;
    editor.style.top = `${view.y + n.y * view.k - 18}px`;
    editor.style.width = `${w}px`;
    editor.style.fontSize = `${Math.max(12, t.font.size * Math.min(view.k, 1.4))}px`;
  }

  function commitEdit() {
    if (!editing) return;
    const id = editing;
    const text = editor.value.trim();
    cancelEdit();
    const n = byId.get(id);
    if (n && text && text !== n.text) {
      n.text = text; // optimistic
      sizeCache.clear();
      scheduleRender();
      mutate('PATCH', `/nodes/${id}`, { text });
    }
  }

  function cancelEdit() {
    editing = null;
    editor.hidden = true;
    svg.focus({ preventScroll: true });
  }

  editor.addEventListener('keydown', (e) => {
    e.stopPropagation();
    if (e.key === 'Enter') { e.preventDefault(); commitEdit(); }
    else if (e.key === 'Escape') { e.preventDefault(); cancelEdit(); }
    else if (e.key === 'Tab') { e.preventDefault(); commitEdit(); addChild(); }
  });
  editor.addEventListener('blur', () => { if (editing) commitEdit(); });

  // ------------------------------------------------------------- keyboard ---
  document.addEventListener('keydown', (e) => {
    if (!map || editing) return;
    const tag = document.activeElement && document.activeElement.tagName;
    if (tag === 'INPUT' || tag === 'SELECT' || tag === 'TEXTAREA') return;
    const r = svg.getBoundingClientRect();
    const handlers = {
      Tab: addChild,
      Enter: addSibling,
      F2: () => selectedId && startEdit(selectedId),
      Delete: deleteSelected,
      Backspace: deleteSelected,
      ' ': () => toggleCollapse(),
      Escape: () => select(null),
      i: () => togglePanel(),
      I: () => togglePanel(),
      F1: showHelp,
      '?': showHelp,
      '+': () => zoomAt(r.width / 2, r.height / 2, 1.2),
      '=': () => zoomAt(r.width / 2, r.height / 2, 1.2),
      '-': () => zoomAt(r.width / 2, r.height / 2, 1 / 1.2),
      '0': zoomToFit,
      ArrowUp: () => navigate('ArrowUp'),
      ArrowDown: () => navigate('ArrowDown'),
      ArrowLeft: () => navigate('ArrowLeft'),
      ArrowRight: () => navigate('ArrowRight'),
    };
    const h = handlers[e.key];
    if (h && !e.ctrlKey && !e.metaKey && !e.altKey) {
      e.preventDefault();
      h();
    }
  });

  // -------------------------------------------------------------- toolbar ---
  function updateToolbar() {
    const n = selectedId && byId.get(selectedId);
    for (const b of document.querySelectorAll('[data-action="delete"],[data-action="edit"],[data-action="toggle"]')) {
      b.disabled = !n || (b.dataset.action === 'delete' && isRoot(n)) ||
        (b.dataset.action === 'toggle' && kids(n.id).length === 0);
    }
    shapeSelect.disabled = !n;
    if (n) shapeSelect.value = n.shape;
    colorDot.style.background = n ? n.color : 'transparent';
    for (const s of swatchesEl.children) s.classList.toggle('active', !!n && s.dataset.color === n.color);
  }

  for (const c of PALETTE) {
    const b = document.createElement('button');
    b.type = 'button';
    b.className = 'mm-swatch';
    b.style.background = c;
    b.dataset.color = c;
    b.title = c;
    b.addEventListener('click', () => setColor(c));
    swatchesEl.appendChild(b);
  }

  shapeSelect.addEventListener('change', () => setShape(shapeSelect.value));

  titleInput.addEventListener('keydown', (e) => {
    if (e.key === 'Enter') titleInput.blur();
    if (e.key === 'Escape') { titleInput.value = map.title; titleInput.blur(); }
  });
  titleInput.addEventListener('blur', () => {
    const t = titleInput.value.trim();
    if (!t) { titleInput.value = map.title; return; }
    if (t !== map.title) { sizeCache.clear(); mutate('PUT', '', { title: t }); }
  });

  const actions = {
    'add-child': addChild,
    'add-sibling': addSibling,
    edit: () => selectedId && startEdit(selectedId),
    toggle: () => toggleCollapse(),
    delete: deleteSelected,
    'layout-radial': () => applyLayout('radial'),
    'layout-tree': () => applyLayout('tree'),
    'zoom-in': () => { const r = svg.getBoundingClientRect(); zoomAt(r.width / 2, r.height / 2, 1.2); },
    'zoom-out': () => { const r = svg.getBoundingClientRect(); zoomAt(r.width / 2, r.height / 2, 1 / 1.2); },
    'zoom-fit': zoomToFit,
    export: (b) => exportAs(b.dataset.format),
    import: () => importInput.click(),
    panel: () => togglePanel(),
    help: showHelp,
    'assign-person': assignSelectedPerson,
  };
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-action]');
    if (!b || !actions[b.dataset.action]) return;
    e.preventDefault();
    actions[b.dataset.action](b);
  });

  // --------------------------------------------------------------- export ---
  const SERVER_FORMATS = { md: '.md', opml: '.opml', json: '.json', mm: '.mm' };

  function toast(html, kind = 'success', ms = 6000) {
    toastEl.className = `mm-toast alert alert-${kind}`;
    toastEl.innerHTML = html;
    toastEl.hidden = false;
    clearTimeout(toast.timer);
    toast.timer = setTimeout(() => { toastEl.hidden = true; }, ms);
  }

  const escapeHtml = (t) => t.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

  /** Self-contained SVG of the whole map (no selection marks, own viewBox). */
  function buildExportSvg({ background = '#ffffff', grid = false } = {}) {
    const b = contentBounds();
    const pad = 40;
    const clone = svg.cloneNode(true);
    clone.removeAttribute('id');
    clone.removeAttribute('class');
    const gridRect = clone.querySelector('#mm-grid-rect');
    clone.querySelectorAll('.is-selected,.is-drop-target').forEach((g) => g.classList.remove('is-selected', 'is-drop-target'));
    clone.querySelector('#mm-viewport').removeAttribute('transform');
    const w = Math.ceil(b.w + pad * 2), h = Math.ceil(b.h + pad * 2);
    const box = { x: b.x - pad, y: b.y - pad, width: w, height: h };
    clone.setAttribute('xmlns', NS);
    clone.setAttribute('viewBox', `${box.x} ${box.y} ${w} ${h}`);
    clone.setAttribute('width', w);
    clone.setAttribute('height', h);
    // CSS variables do not survive serialisation – resolve the grid colour
    clone.querySelectorAll('#mm-grid circle').forEach((c) => c.setAttribute('fill', '#d5dbe3'));
    if (grid) {
      Object.entries(box).forEach(([k, v]) => gridRect.setAttribute(k, v));
    } else {
      gridRect.remove();
    }
    if (background !== 'transparent') {
      const bg = document.createElementNS(NS, 'rect');
      Object.entries({ ...box, fill: background }).forEach(([k, v]) => bg.setAttribute(k, v));
      clone.insertBefore(bg, grid ? gridRect : clone.querySelector('#mm-viewport'));
    }
    return { markup: '<?xml version="1.0" encoding="UTF-8"?>\n' + new XMLSerializer().serializeToString(clone), w, h };
  }

  /** Rasterises the SVG through an HTML5 canvas. */
  function renderPng({ scale = 2, background = '#ffffff', grid = false } = {}) {
    const { markup, w, h } = buildExportSvg({ background, grid });
    return new Promise((resolve, reject) => {
      const img = new Image();
      img.onload = () => {
        const maxPixels = 16384;
        const s = Math.min(scale, maxPixels / w, maxPixels / h);
        const canvas = document.createElement('canvas');
        canvas.width = Math.round(w * s);
        canvas.height = Math.round(h * s);
        const ctx = canvas.getContext('2d');
        ctx.scale(s, s);
        ctx.drawImage(img, 0, 0, w, h);
        canvas.toBlob((blob) => (blob ? resolve(blob) : reject(new Error(t('canvasEmpty')))), 'image/png');
      };
      img.onerror = () => reject(new Error(t('svgRasterFailed')));
      img.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(markup);
    });
  }

  function fileBase() {
    return map.title.replace(/[^\p{L}\p{N}_-]+/gu, '_') || 'mindmap';
  }

  function download(blob, ext) {
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = fileBase() + ext;
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(a.href), 1000);
  }

  const blobToDataUrl = (blob) => new Promise((resolve, reject) => {
    const r = new FileReader();
    r.onload = () => resolve(r.result);
    r.onerror = () => reject(r.error);
    r.readAsDataURL(blob);
  });

  /** Desktop mode: let the server write the file into the export directory. */
  async function saveOnServer(format, blob) {
    const body = { format };
    if (blob) body.data = await blobToDataUrl(blob);
    const saved = await api('POST', '/exports', body);
    toast(`<i class="ti ti-circle-check me-1"></i> ${escapeHtml(t('savedTo'))} <code>${escapeHtml(saved.path)}</code>`);
  }

  function pngOptions() {
    const checked = document.querySelector('input[name="png-scale"]:checked');
    return {
      scale: checked ? Number(checked.value) : 2,
      background: document.getElementById('png-background').value,
      grid: document.getElementById('png-grid').checked,
    };
  }

  async function exportAs(format, options) {
    try {
      if (format in SERVER_FORMATS) {
        if (desktopMode) await saveOnServer(format);
        else window.location.href = `/mindmaps/${encodeURIComponent(mapId)}/export.${format}`;
        return;
      }
      let blob;
      if (format === 'png') blob = await renderPng(options || pngOptions());
      else if (format === 'svg') blob = new Blob([buildExportSvg().markup], { type: 'image/svg+xml' });
      else throw new Error(t('unknownFormat', format));
      if (desktopMode) await saveOnServer(format, blob);
      else download(blob, '.' + format);
    } catch (e) {
      setStatus('error', e.message);
      toast(escapeHtml(t('exportFailed', e.message)), 'danger');
    }
  }

  // --------------------------------------------------------------- import ---
  importInput.addEventListener('change', async () => {
    const file = importInput.files[0];
    importInput.value = '';
    if (!file) return;
    const parent = (selectedId && byId.get(selectedId)) || root();
    try {
      const content = await file.text();
      const before = new Set(byId.keys());
      const data = await api('POST', '/import', { parentId: parent.id, fileName: file.name, content });
      setMap(data);
      const created = data.nodes.filter((n) => !before.has(n.id));
      if (created.length) select(created[0].id);
      zoomToFit();
      toast(`<i class="ti ti-file-import me-1"></i> ` +
        t('importDone', created.length, escapeHtml(file.name), escapeHtml(parent.text)));
    } catch (e) {
      toast(escapeHtml(t('importFailed', e.message)), 'danger', 9000);
    }
  });

  // --------------------------------------------------------- details panel ---
  const PANEL_KEY = 'mm-panel-open';

  function openMap(id, nodeId) {
    if (!id) return;
    window.location.href = `/mindmaps/${encodeURIComponent(id)}` + (nodeId ? `?node=${encodeURIComponent(nodeId)}` : '');
  }

  function togglePanel(force) {
    const open = force !== undefined ? force : panel.hidden;
    panel.hidden = !open;
    app.classList.toggle('has-panel', open);
    panelToggle.classList.toggle('active', open);
    panelToggle.setAttribute('aria-pressed', String(open));
    try { localStorage.setItem(PANEL_KEY, open ? '1' : ''); } catch (_) { /* ignore */ }
    if (open) { loadRefs(); loadBacklinks(); }
    renderPanel();
    scheduleRender();
  }

  function showHelp() {
    const m = document.getElementById('help-modal');
    if (m && window.bootstrap) window.bootstrap.Modal.getOrCreateInstance(m).show();
  }

  /** Loads persons, maps and projects for selects, avatars and link markers. */
  async function loadRefs() {
    try {
      const [persons, maps, projects] = await Promise.all(
        ['/api/v1/persons', '/api/v1/mindmaps', '/api/v1/projects'].map((u) => fetch(u).then((r) => (r.ok ? r.json() : []))));
      refs.persons = new Map(persons.map((p) => [p.id, p]));
      refs.maps = maps;
      refs.projects = projects;
      renderPanel();
      scheduleRender();
    } catch (_) { /* panel stays usable with what we have */ }
  }

  async function loadBacklinks() {
    try {
      const res = await fetch(API + '/backlinks');
      const list = res.ok ? await res.json() : [];
      backlinksEl.replaceChildren();
      if (!list.length) {
        const p = document.createElement('div');
        p.className = 'text-secondary';
        p.textContent = t('noBacklinks');
        backlinksEl.appendChild(p);
        return;
      }
      const ul = document.createElement('div');
      ul.className = 'list-group list-group-flush';
      for (const b of list) {
        const a = document.createElement('a');
        a.className = 'list-group-item list-group-item-action px-0 py-1';
        a.href = `/mindmaps/${encodeURIComponent(b.mindmapId)}?node=${encodeURIComponent(b.nodeId)}`;
        const small = document.createElement('div');
        small.className = 'text-secondary small';
        small.textContent = b.mindmapTitle;
        const txt = document.createElement('div');
        txt.textContent = b.nodeText;
        a.append(small, txt);
        ul.appendChild(a);
      }
      backlinksEl.appendChild(ul);
    } catch (_) { /* ignore */ }
  }

  function option(value, text, selected) {
    const o = document.createElement('option');
    o.value = value;
    o.textContent = text;
    if (selected) o.selected = true;
    return o;
  }

  function renderProjectBadge() {
    const p = map && map.projectId ? refs.projects.find((x) => x.id === map.projectId) : null;
    projectBadge.hidden = !p;
    if (p) {
      projectBadge.href = `/projects/${encodeURIComponent(p.id)}`;
      projectBadge.replaceChildren();
      const i = document.createElement('i');
      i.className = 'ti ti-folder me-1';
      projectBadge.append(i, document.createTextNode(p.name));
    }
  }

  function renderPanel() {
    if (!map) return;
    renderProjectBadge();
    if (panel.hidden) return;

    // map section: project
    if (document.activeElement !== projectEl) {
      projectEl.replaceChildren(option('', t('noProject'), !map.projectId));
      for (const p of refs.projects) projectEl.appendChild(option(p.id, p.name, p.id === map.projectId));
    }

    const n = selectedId && byId.get(selectedId);
    panelNone.hidden = !!n;
    panelNode.hidden = !n;
    if (!n) { commitDescription(); descNodeId = null; return; }

    panelNodeText.textContent = n.text;

    // description (never overwrite what the user is typing)
    if (descNodeId !== n.id) {
      commitDescription();
      descNodeId = n.id;
      descEl.value = n.description || '';
    } else if (document.activeElement !== descEl) {
      descEl.value = n.description || '';
    }

    // assigned persons
    assigneesEl.replaceChildren();
    const ids = n.assigneeIds || [];
    if (!ids.length) {
      const s = document.createElement('span');
      s.className = 'text-secondary small';
      s.textContent = t('noAssignees');
      assigneesEl.appendChild(s);
    }
    for (const id of ids) {
      const p = refs.persons.get(id);
      const chip = document.createElement('span');
      chip.className = 'badge bg-light text-dark d-inline-flex align-items-center gap-1 mm-chip';
      const av = document.createElement('span');
      av.className = 'avatar avatar-xs';
      av.style.background = personColor(id);
      av.style.color = '#fff';
      av.textContent = p ? p.initials : '?';
      const name = document.createElement('a');
      name.href = `/persons/${encodeURIComponent(id)}`;
      name.className = 'text-reset';
      name.textContent = p ? p.name : '?';
      const x = document.createElement('button');
      x.type = 'button';
      x.className = 'btn-close btn-close-sm ms-1';
      x.title = t('removePerson', p ? p.name : '?');
      x.setAttribute('aria-label', x.title);
      x.addEventListener('click', () => setAssignees(n.id, ids.filter((a) => a !== id)));
      chip.append(av, name, x);
      assigneesEl.appendChild(chip);
    }
    const free = [...refs.persons.values()].filter((p) => !ids.includes(p.id));
    personAddEl.replaceChildren(option('', refs.persons.size ? (free.length ? t('choosePerson') : t('allAssigned')) : t('noPersons'), true));
    for (const p of free) personAddEl.appendChild(option(p.id, p.role ? `${p.name} (${p.role})` : p.name));
    personAddEl.disabled = !free.length;

    // link to another map, grouped by project
    if (document.activeElement !== linkEl) {
      linkEl.replaceChildren(option('', t('noLink'), !n.linkedMindmapId));
      const others = refs.maps.filter((m) => m.id !== map.id);
      const groups = new Map();
      for (const m of others) {
        const key = m.projectName || t('noProject');
        if (!groups.has(key)) groups.set(key, []);
        groups.get(key).push(m);
      }
      for (const [label, list] of [...groups].sort((a, b) => a[0].localeCompare(b[0]))) {
        const og = document.createElement('optgroup');
        og.label = label;
        for (const m of list.sort((a, b) => a.title.localeCompare(b.title))) og.appendChild(option(m.id, m.title, m.id === n.linkedMindmapId));
        linkEl.appendChild(og);
      }
      if (n.linkedMindmapId && !others.some((m) => m.id === n.linkedMindmapId)) {
        linkEl.appendChild(option(n.linkedMindmapId, t('linkMissing'), true));
      }
    }
    linkOpenEl.classList.toggle('disabled', !n.linkedMindmapId);
    linkOpenEl.href = n.linkedMindmapId ? `/mindmaps/${encodeURIComponent(n.linkedMindmapId)}` : '#';
  }

  function commitDescription() {
    if (!descNodeId) return;
    const n = byId.get(descNodeId);
    const value = descEl.value.trim();
    if (!n || value === (n.description || '')) return;
    n.description = value; // optimistic
    scheduleRender();
    mutate('PATCH', `/nodes/${n.id}`, { description: value });
  }

  function setAssignees(nodeId, ids) {
    const n = byId.get(nodeId);
    if (!n) return;
    n.assigneeIds = ids; // optimistic
    renderPanel();
    scheduleRender();
    mutate('PATCH', `/nodes/${nodeId}`, { assigneeIds: ids });
  }

  function assignSelectedPerson() {
    const n = selectedId && byId.get(selectedId);
    const id = personAddEl.value;
    if (!n || !id) return;
    setAssignees(n.id, [...(n.assigneeIds || []), id]);
  }

  descEl.addEventListener('blur', commitDescription);
  descEl.addEventListener('keydown', (e) => {
    e.stopPropagation();
    if (e.key === 'Enter' && (e.ctrlKey || e.metaKey)) { e.preventDefault(); commitDescription(); }
    if (e.key === 'Escape') {
      const n = descNodeId && byId.get(descNodeId);
      descEl.value = n ? n.description || '' : '';
      descEl.blur();
    }
  });
  personAddEl.addEventListener('change', assignSelectedPerson);
  linkEl.addEventListener('change', () => {
    const n = selectedId && byId.get(selectedId);
    if (!n) return;
    n.linkedMindmapId = linkEl.value; // optimistic
    renderPanel();
    scheduleRender();
    mutate('PATCH', `/nodes/${n.id}`, { linkedMindmapId: linkEl.value });
  });
  projectEl.addEventListener('change', async () => {
    const data = await mutate('PUT', '/project', { projectId: projectEl.value });
    if (data) toast(`<i class="ti ti-folder me-1"></i> ${escapeHtml(t('projectChanged'))}`, 'success', 2500);
  });
  linkOpenEl.addEventListener('click', (e) => {
    if (linkOpenEl.classList.contains('disabled')) e.preventDefault();
  });
  // persons / maps may have been edited in another tab
  window.addEventListener('focus', loadRefs);

  // ------------------------------------------------------------- live sync ---
  function connectEvents() {
    if (!window.EventSource) return;
    const es = new EventSource(API + '/events');
    es.onmessage = (e) => {
      let ev;
      try { ev = JSON.parse(e.data); } catch (_) { return; }
      if (ev.kind === 'deleted') { window.location.href = '/'; return; }
      if (document.activeElement === descEl) return; // reload after the description is committed
      if (map && ev.version !== map.updatedAt && !drag && !editing && pending === 0) {
        sizeCache.clear();
        reload().catch(() => {});
      }
    };
  }

  // ----------------------------------------------------------------- init ---
  window.addEventListener('resize', scheduleRender);

  let panelWanted = false;
  try { panelWanted = localStorage.getItem(PANEL_KEY) === '1'; } catch (_) { /* ignore */ }

  reload()
    .then(() => {
      const params = new URLSearchParams(window.location.search);
      // `?node=<id>` (search results, backlinks, person pages): select and centre that element
      const wanted = params.get('node');
      const target = wanted && byId.get(wanted);
      if (target) {
        let p = target; // expand collapsed ancestors so the element is visible
        while (p.parentId) { p = byId.get(p.parentId); if (p.collapsed) { p.collapsed = false; mutate('PATCH', `/nodes/${p.id}`, { collapsed: false }); } }
      }
      select(target ? target.id : root().id);
      requestAnimationFrame(() => {
        zoomToFit();
        if (target) centerOn(target.x, target.y);
      });
      if (wanted && !target) toast(escapeHtml(t('nodeNotFound')), 'warning', 4000);
      if (panelWanted || (target && target.description)) togglePanel(true);
      else loadRefs();
      connectEvents();
      // `?export=<format>` (links from the overview): export once, then drop the parameter
      const fmt = params.get('export');
      if (fmt || wanted) history.replaceState(null, '', window.location.pathname);
      if (fmt) {
        requestAnimationFrame(() => requestAnimationFrame(() => exportAs(fmt, { scale: 2, background: '#ffffff' })));
      }
    })
    .catch((e) => setStatus('error', e.message));
})();

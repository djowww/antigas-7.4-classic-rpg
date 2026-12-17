/* Antigas Item Editor: user interface. Data formats live in lib.js. */
(function () {
  'use strict';
  const L = window.ItemEditorLib;
  const $ = id => document.getElementById(id);
  const S = {
    otb: null, xml: null, xmlErrors: [], dat: null, spr: null, retired: new Set(),
    dirHandle: null, byId: new Map(), original: new Map(), added: new Set(),
    problems: [], problemsById: new Map(), visible: [], selected: null, dirty: false
  };
  const ROW = 44;
  const spriteCache = new Map();

  // ---------------------------------------------------------------- loading
  function toast(text, ms) {
    const t = $('toast');
    t.textContent = text;
    t.hidden = false;
    clearTimeout(toast.timer);
    toast.timer = setTimeout(() => { t.hidden = true; }, ms || 3500);
  }

  async function loadFiles(files) {
    const byName = {};
    for (const f of files) byName[f.name.toLowerCase()] = f;
    try {
      if (byName['tibia.dat']) S.dat = L.datParse(await byName['tibia.dat'].arrayBuffer());
      if (byName['tibia.spr']) S.spr = L.sprReader(await byName['tibia.spr'].arrayBuffer());
      if (byName['retired-items.json']) S.retired = L.retiredIds(await byName['retired-items.json'].text());
      if (byName['items.otb'] || byName['items.xml']) {
        if (!byName['items.otb'] || !byName['items.xml']) throw new Error('Open items.otb and items.xml together');
        S.otb = L.otbParse(await byName['items.otb'].arrayBuffer());
        const parsed = L.itemsXmlParse(await byName['items.xml'].text());
        S.xml = parsed.items;
        S.xmlErrors = parsed.errors;
        S.added.clear();
        indexItems(true);
      }
    } catch (e) {
      toast('Could not read the files: ' + e.message, 6000);
      return;
    }
    spriteCache.clear();
    if (S.dat && S.spr && S.spr.signature !== 0x439852BE) toast('Tibia.spr signature differs from the 7.72 client of Antigas', 6000);
    refreshAll();
    const missing = [];
    if (!S.otb) missing.push('data/items');
    if (!S.spr || !S.dat) missing.push('client sprites');
    if (missing.length && S.otb) toast('Loaded. Still missing: ' + missing.join(' and '));
  }

  async function filesOfDir(handle, names) {
    const files = [];
    for (const name of names) {
      try { files.push(await (await handle.getFileHandle(name)).getFile()); } catch (e) { /* optional */ }
    }
    return files;
  }

  async function openItemsDir() {
    if (!window.showDirectoryPicker) { $('file-input').click(); return; }
    try {
      const dir = await window.showDirectoryPicker({ id: 'antigas-items', mode: 'readwrite' });
      const files = await filesOfDir(dir, ['items.otb', 'items.xml', 'retired-items.json']);
      if (files.length < 2) { toast('This folder has no items.otb and items.xml: pick data/items of the repository', 6000); return; }
      S.dirHandle = dir;
      await loadFiles(files);
    } catch (e) { if (e.name !== 'AbortError') toast(e.message, 6000); }
  }

  async function openClientDir() {
    if (!window.showDirectoryPicker) { $('file-input').click(); return; }
    try {
      const dir = await window.showDirectoryPicker({ id: 'antigas-client', mode: 'read' });
      const files = await filesOfDir(dir, ['Tibia.dat', 'Tibia.spr']);
      if (files.length < 2) { toast('This folder has no Tibia.dat and Tibia.spr (use client/data/things/772)', 6000); return; }
      await loadFiles(files);
    } catch (e) { if (e.name !== 'AbortError') toast(e.message, 6000); }
  }

  function snapshot(id) {
    const e = S.byId.get(id);
    return JSON.stringify([e.otb ? [e.otb.group, e.otb.flags, e.otb.attrs] : null, e.xml]);
  }

  function indexItems(resetOriginal) {
    S.byId.clear();
    S.otb.items.forEach(it => {
      const id = L.otbItem.serverId(it);
      S.byId.set(id, { id, otb: it, xml: null });
    });
    S.xml.forEach(x => {
      const e = S.byId.get(x.id) || { id: x.id, otb: null, xml: null };
      e.xml = x;
      S.byId.set(x.id, e);
    });
    if (resetOriginal) {
      S.original.clear();
      S.byId.forEach((e, id) => S.original.set(id, snapshot(id)));
      S.dirty = false;
    }
  }

  // ---------------------------------------------------------------- helpers
  function attrValue(x, key) {
    if (!x) return null;
    const a = x.attributes.find(a => a.key.toLowerCase() === key);
    return a ? a.value : null;
  }
  function spriteId(e) {
    const target = attrValue(e.xml, 'disguisetarget');
    if (target && attrValue(e.xml, 'disguise')) return Number(target);
    return e.otb ? L.otbItem.clientId(e.otb) : e.id;
  }
  function displayName(e) {
    if (!e || !e.xml) return '(not in items.xml)';
    return e.xml.name || '(no name)';
  }
  function isChanged(id) { return S.added.has(id) || S.original.get(id) !== snapshot(id); }

  function spriteCanvas(clientId, frame) {
    const key = clientId + ':' + (frame || 0);
    if (spriteCache.has(key)) return spriteCache.get(key);
    let canvas = null;
    if (S.dat && S.spr) {
      const thing = S.dat.items.get(clientId);
      if (thing) {
        const img = L.thingPixels(thing, S.spr, frame);
        canvas = document.createElement('canvas');
        canvas.width = img.width;
        canvas.height = img.height;
        canvas.getContext('2d').putImageData(new ImageData(img.data, img.width, img.height), 0, 0);
      }
    }
    if (spriteCache.size > 4000) spriteCache.clear();
    spriteCache.set(key, canvas);
    return canvas;
  }
  function drawInto(target, clientId, size, frame) {
    const ctx = target.getContext('2d');
    ctx.imageSmoothingEnabled = false;
    ctx.clearRect(0, 0, target.width, target.height);
    const src = spriteCanvas(clientId, frame);
    if (!src) return;
    let scale = Math.min(size / src.width, size / src.height);
    if (size >= 64) scale = Math.max(1, Math.min(3, Math.floor(scale)));
    else scale = Math.min(1, scale);
    const w = src.width * scale;
    const h = src.height * scale;
    ctx.drawImage(src, Math.round((target.width - w) / 2), Math.round((target.height - h) / 2), w, h);
  }

  // ---------------------------------------------------------------- checks
  let checkTimer = null;
  function runChecks() {
    S.problems = L.check(S.otb, S.xml, S.dat, S.xmlErrors, S.retired);
    S.problemsById = new Map();
    S.problems.forEach(p => {
      if (p.id === null) return;
      if (!S.problemsById.has(p.id)) S.problemsById.set(p.id, []);
      S.problemsById.get(p.id).push(p);
    });
    const errors = S.problems.filter(p => p.level === 'error').length;
    $('problem-count').textContent = S.problems.length;
    $('btn-problems').classList.toggle('has-errors', errors > 0);
    $('btn-problems').classList.toggle('has-warnings', !errors && S.problems.length > 0);
    if (!$('problems').hidden) renderProblems();
  }
  function scheduleChecks() {
    clearTimeout(checkTimer);
    checkTimer = setTimeout(() => { runChecks(); renderList(); renderItemProblems(); }, 250);
  }

  function changed(id) {
    S.dirty = true;
    $('btn-save').disabled = false;
    scheduleChecks();
    const row = document.querySelector('.row[data-id="' + id + '"] .dot');
    if (row) row.className = 'dot changed';
    const badge = $('changed-badge');
    if (badge) badge.hidden = !isChanged(id);
  }

  // ---------------------------------------------------------------- list
  function applyFilter() {
    const q = $('search').value.trim().toLowerCase();
    const filter = $('filter').value;
    const ids = Array.from(S.byId.keys()).sort((a, b) => a - b);
    S.visible = ids.filter(id => {
      const e = S.byId.get(id);
      if (q) {
        if (/^\d+$/.test(q)) { if (!String(id).startsWith(q)) return false; }
        else if (!displayName(e).toLowerCase().includes(q)) return false;
      }
      if (filter === 'active' && S.retired.has(id)) return false;
      if (filter === 'changed' && !isChanged(id)) return false;
      if (filter === 'problems' && !S.problemsById.has(id)) return false;
      if (filter === 'custom' && !attrValue(e.xml, 'disguise')) return false;
      return true;
    });
    $('list-count').textContent = S.visible.length + ' of ' + S.byId.size + ' items';
    $('list-inner').style.height = S.visible.length * ROW + 'px';
  }

  function renderList() {
    if (!S.otb) return;
    const list = $('list');
    const inner = $('list-inner');
    const first = Math.max(0, Math.floor(list.scrollTop / ROW) - 5);
    const last = Math.min(S.visible.length, first + Math.ceil(list.clientHeight / ROW) + 10);
    inner.textContent = '';
    for (let i = first; i < last; i++) {
      const id = S.visible[i];
      const e = S.byId.get(id);
      const row = document.createElement('div');
      row.className = 'row' + (id === S.selected ? ' active' : '');
      row.style.top = i * ROW + 'px';
      row.dataset.id = id;
      const c = document.createElement('canvas');
      c.width = 32; c.height = 32;
      drawInto(c, spriteId(e), 32);
      const idEl = document.createElement('span');
      idEl.className = 'id';
      idEl.textContent = id;
      const name = document.createElement('span');
      name.className = 'name';
      name.textContent = displayName(e) + (S.retired.has(id) ? ' (retired)' : '');
      if (S.retired.has(id)) name.style.color = 'var(--muted)';
      const dot = document.createElement('span');
      const probs = S.problemsById.get(id);
      dot.className = 'dot' + (isChanged(id) ? ' changed' : probs ? (probs.some(p => p.level === 'error') ? ' error' : ' warning') : '');
      row.append(c, idEl, name, dot);
      inner.appendChild(row);
    }
  }

  function select(id, scroll) {
    if (!S.byId.has(id)) { toast('Item ' + id + ' does not exist'); return; }
    S.selected = id;
    if (scroll) {
      let index = S.visible.indexOf(id);
      if (index < 0) { $('search').value = ''; $('filter').value = 'all'; applyFilter(); index = S.visible.indexOf(id); }
      const list = $('list');
      const top = index * ROW;
      if (top < list.scrollTop || top > list.scrollTop + list.clientHeight - ROW) list.scrollTop = top - list.clientHeight / 2;
    }
    renderList();
    renderDetail();
  }

  // ---------------------------------------------------------------- detail
  function el(tag, attrs, ...children) {
    const n = document.createElement(tag);
    Object.entries(attrs || {}).forEach(([k, v]) => {
      if (k === 'class') n.className = v;
      else if (k.startsWith('on')) n.addEventListener(k.slice(2), v);
      else if (v !== undefined && v !== null && v !== false) n.setAttribute(k, v === true ? '' : v);
    });
    children.flat().forEach(c => { if (c !== null && c !== undefined) n.append(c.nodeType ? c : String(c)); });
    return n;
  }
  function itemLink(id) {
    const e = S.byId.get(Number(id));
    return el('a', { onclick: () => select(Number(id), true), title: 'Go to ' + id }, e ? displayName(e) : 'missing!');
  }

  // dat flag that matches each OTB flag bit (7.55-7.72 Tibia.dat)
  const DAT_FOR_FLAG = { 0: [12], 1: [14], 2: [15], 3: [25], 5: [16], 7: [5], 13: [1, 2, 3], 15: [20], 16: [17], 17: [18], 18: [19], 26: [6] };
  function datHas(thing, bit) {
    if (bit === 6) return !thing.flags.has(13);
    return (DAT_FOR_FLAG[bit] || []).some(f => thing.flags.has(f));
  }

  function renderItemProblems() {
    const card = $('item-problems');
    if (!card) return;
    const probs = S.problemsById.get(S.selected);
    card.textContent = '';
    card.hidden = !probs;
    if (!probs) return;
    card.append(el('h3', {}, 'Problems'),
      el('ul', { class: 'issues' }, probs.map(p => el('li', {}, el('span', { class: 'lvl ' + p.level }, p.level), p.text))));
  }

  let animTimer = null;
  function renderDetail() {
    const box = $('detail');
    box.textContent = '';
    clearInterval(animTimer);
    const id = S.selected;
    const e = S.byId.get(id);
    if (!e) return;
    const cid = spriteId(e);
    const thing = S.dat ? S.dat.items.get(cid) : null;

    // header
    const big = el('canvas', { width: 96, height: 96 });
    drawInto(big, cid, 96);
    if (thing && thing.phases > 1) {
      let frame = 0;
      animTimer = setInterval(() => { frame = (frame + 1) % thing.phases; drawInto(big, cid, 96, frame); }, 500);
    }
    const meta = thing ? thing.w * 32 + '×' + thing.h * 32 + (thing.phases > 1 ? ' · ' + thing.phases + ' frames' : '')
                       : (S.dat ? 'no sprite' : 'open client sprites');
    const tools = el('div', { class: 'tools' },
      el('button', { onclick: () => newBasedOn(id), title: 'Adds a server item with the next free id that looks like this one (disguise)' }, 'New item based on this'),
      el('button', { onclick: () => revert(id), class: 'ghost' }, 'Revert changes'),
      S.added.has(id) ? el('button', { onclick: () => removeAdded(id), class: 'ghost danger' }, 'Delete new item') : null);
    box.append(el('div', { class: 'head' },
      el('div', { class: 'sprite-box' }, big, el('div', { class: 'meta' }, meta)),
      el('div', { class: 'title' },
        el('h2', {}, displayName(e), S.retired.has(id) ? el('span', { class: 'badge', title: 'Listed in retired-items.json: kept only so old saves still load' }, 'retired') : null, el('span', { id: 'changed-badge', class: 'badge changed', hidden: !isChanged(id) }, 'changed')),
        el('div', { class: 'ids' }, 'server id ' + id + ' · client id ' + (e.otb ? L.otbItem.clientId(e.otb) : '?') +
          (cid !== (e.otb && L.otbItem.clientId(e.otb)) ? ' · shown as ' + cid : '')),
        tools)));

    // problems of this item (refreshed after each check, without redrawing the inputs)
    box.append(el('div', { class: 'card', id: 'item-problems', hidden: true }));
    renderItemProblems();

    if (e.xml) box.append(xmlCard(e));
    if (e.otb) box.append(otbCard(e, thing));
    if (thing) box.append(datCard(thing));
    box.append(usedByCard(id));
  }

  function xmlCard(e) {
    const x = e.xml;
    const id = e.id;
    const card = el('div', { class: 'card' }, el('h3', {}, 'Game data', el('small', {}, 'items.xml')));
    card.append(el('div', { class: 'grid2' },
      el('label', { class: 'field' }, el('span', {}, 'Article'),
        el('input', { type: 'text', value: x.article || '', placeholder: 'a / an / (none)',
          oninput: ev => { x.article = ev.target.value === '' ? undefined : ev.target.value; changed(id); } })),
      el('label', { class: 'field' }, el('span', {}, 'Name'),
        el('input', { type: 'text', value: x.name || '', oninput: ev => { x.name = ev.target.value; changed(id); renderList(); } }))));

    const table = el('table', { class: 'attrs' });
    const keys = el('datalist', { id: 'known-keys' }, Array.from(L.KNOWN_KEYS).sort().map(k => el('option', { value: k })));
    const addRows = (list, depth) => {
      list.forEach((a, i) => {
        const ref = el('td', { class: 'ref' });
        const updateRef = () => {
          ref.textContent = '';
          if (L.ID_KEYS.includes(a.key.toLowerCase()) && /^\d+$/.test(a.value) && a.value !== '0') ref.append('→ ', itemLink(a.value));
          if (a.key.toLowerCase() === 'disguisetarget' && /^\d+$/.test(a.value)) {
            const c = el('canvas', { width: 32, height: 32, style: 'vertical-align:middle;image-rendering:pixelated' });
            drawInto(c, Number(a.value), 32);
            ref.append(c, ' client sprite');
          }
        };
        updateRef();
        const tr = el('tr', { class: depth ? 'child' : '' },
          el('td', {}, el('input', { type: 'text', value: a.key, list: 'known-keys', 'aria-label': 'key',
            oninput: ev => { a.key = ev.target.value; updateRef(); changed(id); } })),
          el('td', {}, el('input', { type: 'text', value: a.value, 'aria-label': 'value',
            oninput: ev => { a.value = ev.target.value; updateRef(); changed(id); } })),
          ref,
          el('td', {},
            a.key.toLowerCase() === 'field' ? el('button', { class: 'ghost small', title: 'Add damage/ticks/count/start',
              onclick: () => { a.children.push({ key: 'damage', value: '', children: [] }); changed(id); renderDetail(); } }, '+') : null,
            el('button', { class: 'ghost small danger', title: 'Remove',
              onclick: () => { list.splice(i, 1); changed(id); renderDetail(); } }, '×')));
        table.append(tr);
        if (a.children.length) addRows(a.children, depth + 1);
      });
    };
    addRows(x.attributes, 0);
    card.append(keys, table, el('div', { class: 'row-tools' },
      el('button', { class: 'small', onclick: () => { x.attributes.push({ key: '', value: '', children: [] }); changed(id); renderDetail(); } }, '+ Attribute')));
    return card;
  }

  function otbCard(e, thing) {
    const it = e.otb;
    const id = e.id;
    const O = L.otbItem;
    const card = el('div', { class: 'card' }, el('h3', {}, 'Map flags', el('small', {}, 'items.otb')));
    const group = el('select', { onchange: ev => { it.group = Number(ev.target.value); changed(id); } },
      L.OTB.GROUPS.map((g, i) => el('option', { value: i, selected: it.group === i }, g)));
    const speed = O.speed(it);
    const light = O.light(it);
    const top = O.topOrder(it);
    const num = (value, onset, placeholder) => el('input', { type: 'number', min: 0, max: 65535, value: value === null || value === undefined ? '' : value, placeholder,
      oninput: ev => { const v = ev.target.value === '' ? null : Math.max(0, Math.min(65535, Number(ev.target.value))); onset(v); changed(id); } });
    card.append(el('div', { class: 'grid2' },
      el('label', { class: 'field' }, el('span', {}, 'Group'), group),
      el('label', { class: 'field' }, el('span', {}, 'Ground speed'), num(speed, v => O.setSpeed(it, v), 'none')),
      el('label', { class: 'field' }, el('span', {}, 'Light level'), num(light && light.level, v => {
        const cur = O.light(it) || { level: 0, color: 0 };
        O.setLight(it, v === null ? null : { level: v, color: cur.color });
      }, 'none')),
      el('label', { class: 'field' }, el('span', {}, 'Light color (0-215)'), num(light && light.color, v => {
        const cur = O.light(it) || { level: 0, color: 0 };
        O.setLight(it, { level: cur.level, color: v || 0 });
      }, 'none')),
      el('label', { class: 'field' }, el('span', {}, 'Stack order'), el('select', {
        onchange: ev => { O.setTopOrder(it, ev.target.value === '' ? null : Number(ev.target.value)); changed(id); } },
        el('option', { value: '', selected: top === null }, 'Normal'),
        [1, 2, 3].map(v => el('option', { value: v, selected: top === v }, L.OTB.TOP_ORDERS[v]))))));
    const flags = el('div', { class: 'flags' });
    L.OTB.FLAGS.forEach((name, bit) => {
      if (name === 'Unused') return;
      const on = O.hasFlag(it, bit);
      const differs = thing && (bit in DAT_FOR_FLAG || bit === 6) && datHas(thing, bit) !== on;
      flags.append(el('label', { class: differs ? 'differs' : '', title: differs ? 'Tibia.dat says ' + (datHas(thing, bit) ? 'on' : 'off') : '' },
        el('input', { type: 'checkbox', checked: on, onchange: ev => { O.setFlag(it, bit, ev.target.checked); changed(id); renderDetail(); } }), name));
    });
    card.append(flags);
    if (thing) {
      card.append(el('div', { class: 'row-tools' }, el('button', { class: 'small ghost',
        title: 'Set the flags that the client also has (orange ones) to what Tibia.dat says',
        onclick: () => {
          Object.keys(DAT_FOR_FLAG).map(Number).concat([6]).forEach(bit => O.setFlag(it, bit, datHas(thing, bit)));
          changed(id); renderDetail();
        } }, 'Copy flags from Tibia.dat')));
    }
    return card;
  }

  const DAT_NAMES = { 0: 'Ground', 1: 'Clip', 2: 'Bottom', 3: 'Top', 4: 'Container', 5: 'Stackable', 6: 'Force use',
    7: 'Multi use', 8: 'Writable', 9: 'Writable once', 10: 'Fluid container', 11: 'Splash', 12: 'Not walkable',
    13: 'Not moveable', 14: 'Block projectile', 15: 'Not pathable', 16: 'Pickupable', 17: 'Hangable', 18: 'Hook south',
    19: 'Hook east', 20: 'Rotateable', 21: 'Light', 22: "Don't hide", 23: 'Floor change', 24: 'Displacement',
    25: 'Elevation', 26: 'Lying corpse', 27: 'Animate always', 28: 'Minimap color', 29: 'Lens help', 30: 'Full ground' };
  function datCard(thing) {
    const flags = Array.from(thing.flags).sort((a, b) => a - b).map(f => DAT_NAMES[f] || ('#' + f)).join(', ') || 'none';
    return el('div', { class: 'card' }, el('h3', {}, 'Client', el('small', {}, 'Tibia.dat (read only)')),
      el('div', { class: 'kv' },
        el('span', {}, 'Size'), el('span', {}, thing.w + '×' + thing.h + ' tiles, ' + thing.phases + ' frame(s), ' + thing.px + '×' + thing.py + ' patterns'),
        el('span', {}, 'Flags'), el('span', {}, flags),
        thing.light ? el('span', {}, 'Light') : null, thing.light ? el('span', {}, 'level ' + thing.light.level + ', color ' + thing.light.color) : null));
  }

  function usedByCard(id) {
    const refs = [];
    S.xml.forEach(x => x.attributes.forEach(a => {
      if (L.ID_KEYS.includes(a.key.toLowerCase()) && Number(a.value) === id) refs.push([x.id, a.key]);
    }));
    const card = el('div', { class: 'card' }, el('h3', {}, 'Used by', el('small', {}, 'other items that turn into this one')));
    if (!refs.length) card.append(el('div', { class: 'hint' }, 'No other item points to ' + id + '.'));
    else card.append(el('div', { class: 'used-by' }, refs.map(([rid, key]) =>
      el('span', {}, el('a', { onclick: () => select(rid, true) }, rid + ' ' + displayName(S.byId.get(rid))), el('span', { class: 'hint' }, '(' + key + ') '))))); 
    return card;
  }

  // ---------------------------------------------------------------- actions
  function newBasedOn(source) {
    const id = L.newItemFrom(S.otb, S.xml, source);
    S.added.add(id);
    indexItems(false);
    S.original.set(id, '');
    changed(id);
    applyFilter();
    runChecks();
    select(id, true);
    toast('Item ' + id + ' added. It shows the sprite of ' + source + ' through disguise + disguisetarget.', 5000);
  }
  function revert(id) {
    const orig = S.original.get(id);
    if (!orig) return;
    const [o, x] = JSON.parse(orig);
    const e = S.byId.get(id);
    if (o && e.otb) { e.otb.group = o[0]; e.otb.flags = o[1]; e.otb.attrs = o[2]; }
    if (x && e.xml) Object.assign(e.xml, x);
    changed(id);
    renderDetail();
  }
  function removeAdded(id) {
    S.otb.items = S.otb.items.filter(it => L.otbItem.serverId(it) !== id);
    S.xml = S.xml.filter(x => x.id !== id);
    S.added.delete(id);
    S.original.delete(id);
    indexItems(false);
    S.dirty = true;
    applyFilter();
    runChecks();
    S.selected = null;
    $('detail').textContent = '';
    renderList();
  }

  async function save() {
    // keep the files' own order (new items were appended with the next free id)
    const otbBytes = L.otbWrite(S.otb);
    const xmlText = L.itemsXmlWrite(S.xml);
    const errors = S.problems.filter(p => p.level === 'error').length;
    try {
      if (S.dirHandle) {
        for (const [name, data] of [['items.otb', otbBytes], ['items.xml', xmlText]]) {
          const w = await (await S.dirHandle.getFileHandle(name, { create: true })).createWritable();
          await w.write(data);
          await w.close();
        }
        toast('Saved items.otb and items.xml' + (errors ? ' (' + errors + ' errors still open)' : ''));
      } else {
        download('items.otb', new Blob([otbBytes], { type: 'application/octet-stream' }));
        download('items.xml', new Blob([xmlText], { type: 'text/xml' }));
        toast('Downloaded items.otb and items.xml: copy them to data/items' + (errors ? ' (' + errors + ' errors still open)' : ''), 6000);
      }
    } catch (e) {
      toast('Save failed: ' + e.message, 6000);
      return;
    }
    S.added.clear();
    indexItems(true);
    $('btn-save').disabled = true;
    applyFilter();
    renderList();
    renderDetail();
  }
  function download(name, blob) {
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = name;
    document.body.appendChild(a);
    a.click();
    setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 1000);
  }

  function renderProblems() {
    const list = $('problem-list');
    list.textContent = '';
    if (!S.problems.length) { list.append(el('p', { class: 'ok' }, 'No problems found.')); return; }
    S.problems.slice().sort((a, b) => (a.level === b.level ? 0 : a.level === 'error' ? -1 : 1)).forEach(p => {
      list.append(el('div', { class: 'issue', onclick: () => { if (p.id !== null) select(p.id, true); } },
        el('span', { class: 'lvl ' + p.level }, p.level), el('span', { class: 'pid' }, p.id === null ? '' : p.id), el('span', {}, p.text)));
    });
  }

  function refreshAll() {
    if (!S.otb) { if (S.dat) toast('Client sprites loaded. Now open data/items.'); return; }
    $('app').classList.remove('empty');
    runChecks();
    applyFilter();
    renderList();
    if (S.selected === null || !S.byId.has(S.selected)) S.selected = S.visible[0];
    renderDetail();
    $('btn-save').disabled = !S.dirty;
  }

  // ---------------------------------------------------------------- wiring
  $('open-items').addEventListener('click', openItemsDir);
  $('open-client').addEventListener('click', openClientDir);
  $('file-input').addEventListener('change', ev => loadFiles(ev.target.files));
  $('btn-save').addEventListener('click', save);
  $('btn-problems').addEventListener('click', () => { $('problems').hidden = !$('problems').hidden; renderProblems(); });
  $('close-problems').addEventListener('click', () => { $('problems').hidden = true; });
  $('search').addEventListener('input', () => { applyFilter(); $('list').scrollTop = 0; renderList(); });
  $('filter').addEventListener('change', () => { applyFilter(); $('list').scrollTop = 0; renderList(); });
  $('list').addEventListener('scroll', () => requestAnimationFrame(renderList));
  $('list').addEventListener('click', ev => {
    const row = ev.target.closest('.row');
    if (row) select(Number(row.dataset.id));
  });
  $('list').addEventListener('keydown', ev => {
    if (ev.key !== 'ArrowDown' && ev.key !== 'ArrowUp') return;
    ev.preventDefault();
    const i = S.visible.indexOf(S.selected) + (ev.key === 'ArrowDown' ? 1 : -1);
    if (i >= 0 && i < S.visible.length) select(S.visible[i], true);
  });
  window.addEventListener('resize', () => renderList());
  window.addEventListener('beforeunload', ev => { if (S.dirty) { ev.preventDefault(); ev.returnValue = ''; } });
  document.addEventListener('dragover', ev => { ev.preventDefault(); document.body.classList.add('dragging'); });
  document.addEventListener('dragleave', () => document.body.classList.remove('dragging'));
  document.addEventListener('drop', ev => {
    ev.preventDefault();
    document.body.classList.remove('dragging');
    loadFiles(ev.dataTransfer.files);
  });
  window.ItemEditor = { state: S, select, loadFiles };
})();

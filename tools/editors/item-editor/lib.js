/* Antigas Item Editor: readers and writers for items.otb, items.xml, Tibia.dat and Tibia.spr.
 * Plain script (no modules) so index.html also works from file://. Node loads it with require(). */
(function (root) {
  'use strict';

  // ------------------------------------------------------------------ OTB
  const OTB = {
    GROUPS: ['None', 'Ground', 'Container', 'Weapon', 'Ammunition', 'Armor', 'Charges', 'Teleport',
             'Magic field', 'Writeable', 'Key', 'Splash', 'Fluid container', 'Door', 'Deprecated'],
    FLAGS: ['Block solid', 'Block projectile', 'Block pathfind', 'Has height', 'Useable', 'Pickupable',
            'Moveable', 'Stackable', 'Floor change down', 'Floor change north', 'Floor change east',
            'Floor change south', 'Floor change west', 'Always on top', 'Readable', 'Rotatable', 'Hangable',
            'Hook south (vertical)', 'Hook east (horizontal)', 'Cannot decay', 'Allow distance read', 'Unused',
            'Client charges', 'Look through', 'Animation', 'Full tile', 'Force use'],
    TOP_ORDERS: ['', 'Clip (borders)', 'Bottom (walls)', 'Top (doors, archways)'],
    ATTR: { SERVERID: 0x10, CLIENTID: 0x11, NAME: 0x12, SPEED: 0x14, LIGHT2: 0x2A, TOPORDER: 0x2B }
  };

  function otbParse(buffer) {
    const raw = new Uint8Array(buffer);
    const stack = [];
    let root = null;
    let pos = 4;
    let props = null;
    while (pos < raw.length) {
      let b = raw[pos++];
      if (b === 0xFE) {
        const node = { type: raw[pos++], bytes: [], children: [] };
        if (stack.length) stack[stack.length - 1].children.push(node); else root = node;
        stack.push(node);
      } else if (b === 0xFF) {
        stack.pop();
      } else {
        if (b === 0xFD) b = raw[pos++];
        stack[stack.length - 1].bytes.push(b);
      }
    }
    if (!root) throw new Error('Not an OTB file');
    const view = new DataView(new Uint8Array(root.bytes).buffer);
    const header = { flags: view.getUint32(0, true), attrs: [] };
    let at = 4;
    while (at < root.bytes.length) {
      const len = view.getUint16(at + 1, true);
      header.attrs.push({ id: root.bytes[at], data: root.bytes.slice(at + 3, at + 3 + len) });
      at += 3 + len;
    }
    const items = root.children.map(itemFromNode);
    void props;
    return { header, items };
  }

  function itemFromNode(node) {
    const b = new Uint8Array(node.bytes);
    const v = new DataView(b.buffer);
    const item = { group: node.type, flags: v.getUint32(0, true), attrs: [] };
    let at = 4;
    while (at < b.length) {
      const id = b[at];
      const len = v.getUint16(at + 1, true);
      item.attrs.push({ id, data: Array.from(b.slice(at + 3, at + 3 + len)) });
      at += 3 + len;
    }
    return item;
  }

  function attr(item, id) {
    return item.attrs.find(a => a.id === id) || null;
  }
  function u16(data) { return data[0] | (data[1] << 8); }
  function setU16(item, id, value, after) {
    let a = attr(item, id);
    const data = [value & 0xFF, (value >> 8) & 0xFF];
    if (a) { a.data = data; return; }
    a = { id, data };
    // keep the usual order: serverid, clientid, speed, light, toporder
    const order = [0x10, 0x11, 0x12, 0x13, 0x14, 0x2A, 0x2B];
    let index = item.attrs.findIndex(x => order.indexOf(x.id) > order.indexOf(id));
    if (index < 0) index = item.attrs.length;
    item.attrs.splice(index, 0, a);
  }
  function removeAttr(item, id) { item.attrs = item.attrs.filter(a => a.id !== id); }

  const otbItem = {
    serverId: it => (attr(it, 0x10) ? u16(attr(it, 0x10).data) : 0),
    clientId: it => (attr(it, 0x11) ? u16(attr(it, 0x11).data) : 0),
    speed: it => (attr(it, 0x14) ? u16(attr(it, 0x14).data) : null),
    light: it => {
      const a = attr(it, 0x2A);
      return a ? { level: u16(a.data), color: u16(a.data.slice(2)) } : null;
    },
    topOrder: it => (attr(it, 0x2B) ? attr(it, 0x2B).data[0] : null),
    setSpeed(it, value) { if (value === null) removeAttr(it, 0x14); else setU16(it, 0x14, value); },
    setClientId(it, value) { setU16(it, 0x11, value); },
    setServerId(it, value) { setU16(it, 0x10, value); },
    setLight(it, light) {
      if (!light) { removeAttr(it, 0x2A); return; }
      setU16(it, 0x2A, 0);
      attr(it, 0x2A).data = [light.level & 0xFF, light.level >> 8, light.color & 0xFF, light.color >> 8];
    },
    setTopOrder(it, value) {
      if (value === null) { removeAttr(it, 0x2B); return; }
      setU16(it, 0x2B, 0);
      attr(it, 0x2B).data = [value];
    },
    hasFlag: (it, bit) => ((it.flags >>> bit) & 1) === 1,
    setFlag(it, bit, on) { it.flags = on ? (it.flags | (1 << bit)) >>> 0 : (it.flags & ~(1 << bit)) >>> 0; }
  };

  function otbWrite(otb) {
    const out = [0, 0, 0, 0];
    const esc = arr => { for (const b of arr) { if (b >= 0xFD) out.push(0xFD); out.push(b); } };
    const u32 = n => [n & 0xFF, (n >>> 8) & 0xFF, (n >>> 16) & 0xFF, (n >>> 24) & 0xFF];
    const attrsBytes = attrs => {
      const r = [];
      for (const a of attrs) r.push(a.id, a.data.length & 0xFF, a.data.length >> 8, ...a.data);
      return r;
    };
    out.push(0xFE, 0);
    esc(u32(otb.header.flags));
    esc(attrsBytes(otb.header.attrs));
    for (const item of otb.items) {
      out.push(0xFE, item.group);
      esc(u32(item.flags));
      esc(attrsBytes(item.attrs));
      out.push(0xFF);
    }
    out.push(0xFF);
    return new Uint8Array(out);
  }

  // ------------------------------------------------------------------ items.xml
  // The file has a fixed shape (written by tools/generate scripts and by this editor):
  //   <item id="1" article="a" name="..." />  or  <item ...> + <attribute key value /> children.
  function xmlUnescape(s) {
    return s.replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&');
  }
  function xmlEscape(s) {
    return String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
  }
  function parseTagAttrs(text) {
    const attrs = [];
    const re = /([A-Za-z_:][\w:.-]*)\s*=\s*"([^"]*)"/g;
    let m;
    while ((m = re.exec(text))) attrs.push([m[1], xmlUnescape(m[2])]);
    return attrs;
  }

  function itemsXmlParse(text) {
    const items = [];
    const errors = [];
    const tagRe = /<(\/?)([A-Za-z_][\w]*)([^>]*?)(\/?)>|<!--[\s\S]*?-->|<\?[\s\S]*?\?>/g;
    const stack = [];
    let item = null;
    let m;
    while ((m = tagRe.exec(text))) {
      if (!m[2]) continue;
      const closing = m[1] === '/';
      const name = m[2];
      const selfClosing = m[4] === '/';
      if (closing) {
        const top = stack.pop();
        if (!top || top.name !== name) errors.push('Unbalanced </' + name + '> near character ' + m.index);
        if (name === 'item') item = null;
        continue;
      }
      const attrs = parseTagAttrs(m[3]);
      if (name === 'item') {
        const obj = {};
        attrs.forEach(([k, v]) => { obj[k] = v; });
        item = { id: Number(obj.id), article: obj.article, name: obj.name, extra: attrs.filter(([k]) => !['id', 'article', 'name'].includes(k)), attributes: [] };
        items.push(item);
        if (!selfClosing) stack.push({ name, node: item });
        else item = null;
      } else if (name === 'attribute') {
        const obj = {};
        attrs.forEach(([k, v]) => { obj[k] = v; });
        const node = { key: obj.key || '', value: obj.value || '', children: [] };
        const parent = stack.length ? stack[stack.length - 1] : null;
        if (parent && parent.name === 'attribute') parent.node.children.push(node);
        else if (parent && parent.name === 'item') parent.node.attributes.push(node);
        else errors.push('<attribute> outside <item> near character ' + m.index);
        if (!selfClosing) stack.push({ name, node });
      } else if (!selfClosing) {
        stack.push({ name, node: null });
      }
    }
    if (stack.length) errors.push('Unclosed tags: ' + stack.map(s => s.name).join(', '));
    return { items, errors };
  }

  function itemsXmlWrite(items) {
    const lines = ['<?xml version="1.0" encoding="UTF-8"?>', '<items>'];
    const attrLine = (a, depth) => {
      const pad = '\t'.repeat(depth);
      const head = pad + '<attribute key="' + xmlEscape(a.key) + '" value="' + xmlEscape(a.value) + '"';
      if (!a.children.length) { lines.push(head + ' />'); return; }
      lines.push(head + '>');
      a.children.forEach(c => attrLine(c, depth + 1));
      lines.push(pad + '</attribute>');
    };
    for (const it of items) {
      let head = '\t<item id="' + it.id + '"';
      if (it.article !== undefined && it.article !== '') head += ' article="' + xmlEscape(it.article) + '"';
      head += ' name="' + xmlEscape(it.name || '') + '"';
      (it.extra || []).forEach(([k, v]) => { head += ' ' + k + '="' + xmlEscape(v) + '"'; });
      if (!it.attributes.length) { lines.push(head + ' />'); continue; }
      lines.push(head + '>');
      it.attributes.forEach(a => attrLine(a, 2));
      lines.push('\t</item>');
    }
    lines.push('</items>');
    return lines.join('\n') + '\n';
  }

  // ------------------------------------------------------------------ Tibia.dat / Tibia.spr (7.55-7.72)
  const DAT_U16 = new Set([0, 8, 9, 25, 28, 29]);
  function datParse(buffer) {
    const d = new DataView(buffer);
    const b = new Uint8Array(buffer);
    const signature = d.getUint32(0, true);
    const itemCount = d.getUint16(4, true);
    let o = 12;
    const items = new Map();
    for (let id = 100; id <= itemCount; id++) {
      const t = { flags: new Set(), w: 1, h: 1, layers: 1, px: 1, py: 1, pz: 1, phases: 1, sprites: null, minimap: null, light: null };
      for (;;) {
        const a = b[o++];
        if (a === 0xFF) break;
        t.flags.add(a);
        if (a === 28) t.minimap = d.getUint16(o, true);
        if (DAT_U16.has(a)) o += 2;
        else if (a === 21) { t.light = { level: d.getUint16(o, true), color: d.getUint16(o + 2, true) }; o += 4; }
        else if (a === 24) o += 4;
      }
      t.w = b[o]; t.h = b[o + 1]; o += 2;
      if (t.w > 1 || t.h > 1) o += 1;
      [t.layers, t.px, t.py, t.pz, t.phases] = [b[o], b[o + 1], b[o + 2], b[o + 3], b[o + 4]];
      o += 5;
      const n = t.w * t.h * t.layers * t.px * t.py * t.pz * t.phases;
      t.sprites = new Uint16Array(n);
      for (let i = 0; i < n; i++) t.sprites[i] = d.getUint16(o + 2 * i, true);
      o += 2 * n;
      items.set(id, t);
    }
    return { signature, itemCount, items };
  }

  function sprReader(buffer) {
    const d = new DataView(buffer);
    const b = new Uint8Array(buffer);
    const count = d.getUint16(4, true);
    return {
      signature: d.getUint32(0, true),
      count,
      // RGBA pixels of one 32x32 sprite
      pixels(index) {
        const px = new Uint8ClampedArray(32 * 32 * 4);
        if (index < 1 || index > count) return px;
        const off = d.getUint32(6 + (index - 1) * 4, true);
        if (!off) return px;
        const size = d.getUint16(off + 3, true);
        let p = off + 5;
        const end = p + size;
        let k = 0;
        while (p < end) {
          const transparent = d.getUint16(p, true);
          const colored = d.getUint16(p + 2, true);
          p += 4;
          k += transparent;
          for (let i = 0; i < colored; i++, k++) {
            const q = k * 4;
            px[q] = b[p]; px[q + 1] = b[p + 1]; px[q + 2] = b[p + 2]; px[q + 3] = 255;
            p += 3;
          }
        }
        return px;
      }
    };
  }

  // RGBA of a whole item (all tiles of the first frame/pattern), size w*32 x h*32
  function thingPixels(thing, spr, frame) {
    const W = thing.w * 32;
    const H = thing.h * 32;
    const out = new Uint8ClampedArray(W * H * 4);
    const phase = (frame || 0) % thing.phases;
    for (let l = 0; l < thing.layers; l++) {
      for (let h = 0; h < thing.h; h++) {
        for (let w = 0; w < thing.w; w++) {
          const index = ((((phase * thing.pz) * thing.py) * thing.px * thing.layers + l) * thing.h + h) * thing.w + w;
          const sp = spr.pixels(thing.sprites[index]);
          const ox = (thing.w - 1 - w) * 32;
          const oy = (thing.h - 1 - h) * 32;
          for (let y = 0; y < 32; y++) {
            for (let x = 0; x < 32; x++) {
              const s = (y * 32 + x) * 4;
              if (!sp[s + 3]) continue;
              const t = ((oy + y) * W + ox + x) * 4;
              out[t] = sp[s]; out[t + 1] = sp[s + 1]; out[t + 2] = sp[s + 2]; out[t + 3] = 255;
            }
          }
        }
      }
    }
    return { width: W, height: H, data: out };
  }

  // ------------------------------------------------------------------ checks
  // Attributes whose value is another item id
  // (disguisetarget is a client id: checked against Tibia.dat below)
  const ID_KEYS = ['decayto', 'transformequipto', 'transformdeequipto', 'rotateto', 'changetarget',
                   'destroytarget', 'writeonceitemid', 'bedtarget', 'bedfree'];
  const KNOWN_KEYS = new Set(['type', 'description', 'weight', 'containersize', 'duration', 'decayto', 'charges',
    'rotateto', 'attack', 'defense', 'armor', 'range', 'hitchance', 'maxhitchance', 'weapontype', 'ammotype',
    'missileeffect', 'slottype', 'transformequipto', 'transformdeequipto', 'changetarget', 'destroytarget',
    'disguisetarget', 'writeable', 'writeonceitemid', 'maxtextlen', 'speedboost', 'fistboost', 'swordboost',
    'clubboost', 'axeboost', 'shieldboost', 'distanceboost', 'magicboost', 'absorbmagic', 'absorbenergy',
    'absorbfire', 'absorbpoison', 'absorblifedrain', 'absorbmanadrain', 'absorbphysical', 'absorbhealing',
    'absorbundefined', 'healthgain', 'healthticks', 'managain', 'manaticks', 'invisible', 'manashield',
    'suppressdrunk', 'field', 'useevent', 'collisionevent', 'separationevent', 'distuse', 'changeuse', 'disguise',
    'corpse', 'destroy', 'showduration', 'stopduration', 'allowpickupable', 'replaceable', 'nutrition',
    'fluidsource', 'avoiddamagetypes', 'minimumlevel', 'beddirection', 'bedtarget', 'bedfree', 'percenthp',
    'percentmp', 'walkstack']);
  const FIELD_KEYS = new Set(['damage', 'ticks', 'count', 'start']);
  const TYPES = ['container', 'chest', 'key', 'door', 'teleport', 'bed', 'rune', 'depot', 'mailbox', 'magicfield'];

  function check(otb, xmlItems, dat, xmlErrors, retired) {
    retired = retired || new Set();
    const problems = [];
    const add = (level, id, text) => problems.push({ level, id, text });
    (xmlErrors || []).forEach(e => add('error', null, 'items.xml: ' + e));
    const otbIds = new Map();
    otb.items.forEach(it => {
      const sid = otbItem.serverId(it);
      if (otbIds.has(sid)) add('error', sid, 'items.otb has this id twice');
      otbIds.set(sid, it);
      const cid = otbItem.clientId(it);
      if (sid !== cid) add('error', sid, 'server id ' + sid + ' differs from client id ' + cid + ' (the server refuses items.otb)');
    });
    const xmlIds = new Map();
    let last = 0;
    xmlItems.forEach(x => {
      if (!Number.isInteger(x.id) || x.id <= 0) { add('error', null, 'items.xml has an item without a valid id'); return; }
      if (xmlIds.has(x.id)) add('error', x.id, 'items.xml has this id twice');
      if (x.id < last && !retired.has(x.id)) add('warning', x.id, 'items.xml is out of order here (after ' + last + ')');
      last = Math.max(last, x.id);
      xmlIds.set(x.id, x);
      if (!otbIds.has(x.id)) add('error', x.id, 'in items.xml but not in items.otb');
      if (!x.name) add('warning', x.id, 'no name');
    });
    otbIds.forEach((it, sid) => { if (sid >= 100 && !xmlIds.has(sid)) add('error', sid, 'in items.otb but not in items.xml'); });

    xmlIds.forEach((x, id) => {
      const it = otbIds.get(id);
      const keys = new Map();
      x.attributes.forEach(a => {
        const key = a.key.toLowerCase();
        keys.set(key, a.value);
        if (!KNOWN_KEYS.has(key)) add('warning', id, 'unknown attribute "' + a.key + '" (the server ignores it)');
        if (ID_KEYS.includes(key) && Number(a.value) !== 0 && !otbIds.has(Number(a.value)))
          add('error', id, a.key + ' points to item ' + a.value + ', which does not exist');
        if (key === 'type' && !TYPES.includes(a.value)) add('error', id, 'type "' + a.value + '" is not one of ' + TYPES.join(', '));
        if (key === 'field') a.children.forEach(c => { if (!FIELD_KEYS.has(c.key.toLowerCase())) add('warning', id, 'field has unknown key "' + c.key + '"'); });
        if (key !== 'field' && key !== 'description' && key !== 'type' && a.value === '') add('warning', id, a.key + ' has an empty value');
      });
      if (keys.has('duration') && !keys.has('decayto') && keys.get('duration') !== '0')
        add('warning', id, 'duration without decayto: the item disappears when it expires');
      if (keys.get('type') === 'container' && !keys.has('containersize'))
        add('warning', id, 'container without containersize');
      if (it) {
        const pick = otbItem.hasFlag(it, 5);
        if (pick && !keys.has('weight')) add('warning', id, 'pickupable item without weight');
        if (it.group === 1 && otbItem.speed(it) === null && !otbItem.hasFlag(it, 0)) add('warning', id, 'ground without speed');
        const cid = otbItem.clientId(it);
        if (retired.has(id)) return;
        if (dat && cid > dat.itemCount) {
          const target = Number(keys.get('disguisetarget') || 0);
          if (!keys.has('disguise') || !target) add('error', id, 'client id ' + cid + ' is past the Tibia.dat (' + dat.itemCount + ' items) and the item has no disguise + disguisetarget');
          else if (target > dat.itemCount) add('error', id, 'disguisetarget ' + target + ' is past the Tibia.dat');
        }
        if (dat && cid >= 100 && cid <= dat.itemCount) {
          const t = dat.items.get(cid);
          if (t) {
            const datPick = t.flags.has(16);
            if (datPick !== pick && !keys.has('disguise')) add('warning', id, 'Pickupable differs from the client (Tibia.dat says ' + (datPick ? 'pickupable' : 'not pickupable') + ')');
            const datStack = t.flags.has(5);
            if (datStack !== otbItem.hasFlag(it, 7) && !keys.has('disguise')) add('warning', id, 'Stackable differs from the client (Tibia.dat says ' + (datStack ? 'stackable' : 'not stackable') + ')');
          }
        }
      }
    });
    return problems;
  }

  // ids of data/items/retired-items.json (server-only leftovers kept so old saves load)
  function retiredIds(json) {
    try { return new Set((JSON.parse(json).ids || []).map(e => e.id)); } catch (e) { return new Set(); }
  }

  // Next free server id after every existing one (new items go at the end)
  function nextFreeId(otb, xmlItems) {
    let max = 0;
    otb.items.forEach(it => { max = Math.max(max, otbItem.serverId(it)); });
    xmlItems.forEach(x => { max = Math.max(max, x.id); });
    return max + 1;
  }

  // New server item that looks like clientId (server id != client id is not allowed,
  // so it gets its own id and shows clientId through disguise + disguisetarget)
  function newItemFrom(otb, xmlItems, source, name) {
    const id = nextFreeId(otb, xmlItems);
    const srcOtb = otb.items.find(it => otbItem.serverId(it) === source);
    if (!srcOtb) throw new Error('Item ' + source + ' not found');
    const it = { group: srcOtb.group, flags: srcOtb.flags, attrs: JSON.parse(JSON.stringify(srcOtb.attrs)) };
    otbItem.setServerId(it, id);
    otbItem.setClientId(it, id);
    otb.items.push(it);
    const srcXml = xmlItems.find(x => x.id === source);
    const x = {
      id,
      article: srcXml ? srcXml.article : undefined,
      name: name || (srcXml ? srcXml.name : 'new item'),
      extra: [],
      attributes: JSON.parse(JSON.stringify(srcXml ? srcXml.attributes : []))
        .filter(a => !['disguise', 'disguisetarget'].includes(a.key.toLowerCase()))
    };
    const srcTarget = srcXml && srcXml.attributes.find(a => a.key.toLowerCase() === 'disguisetarget');
    x.attributes.push({ key: 'disguise', value: '1', children: [] });
    x.attributes.push({ key: 'disguisetarget', value: srcTarget ? srcTarget.value : String(source), children: [] });
    xmlItems.push(x);
    return id;
  }

  const api = { OTB, otbParse, otbWrite, otbItem, itemsXmlParse, itemsXmlWrite, datParse, sprReader, thingPixels,
                check, retiredIds, nextFreeId, newItemFrom, KNOWN_KEYS, ID_KEYS, TYPES };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ItemEditorLib = api;
})(typeof window !== 'undefined' ? window : globalThis);

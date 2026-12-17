// Item Editor (tools/editors/item-editor/lib.js) against the real data/items files.
// Run: node tests/js/item-editor-tests.js
'use strict';
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const L = require('../../tools/editors/item-editor/lib.js');

const ROOT = path.resolve(__dirname, '..', '..');
const read = f => fs.readFileSync(path.join(ROOT, f));
const buf = b => b.buffer.slice(b.byteOffset, b.byteOffset + b.length);
let passed = 0;
function test(name, fn) { fn(); passed++; console.log('ok - ' + name); }

const otbBytes = read('data/items/items.otb');
const xmlText = read('data/items/items.xml').toString('utf8');
const retired = L.retiredIds(read('data/items/retired-items.json').toString('utf8'));

test('items.otb is written back byte for byte', () => {
  const otb = L.otbParse(buf(otbBytes));
  assert.ok(otb.items.length > 5000);
  assert.ok(Buffer.from(L.otbWrite(otb)).equals(otbBytes));
});

test('items.xml is written back character for character', () => {
  const xml = L.itemsXmlParse(xmlText);
  assert.deepStrictEqual(xml.errors, []);
  assert.strictEqual(L.itemsXmlWrite(xml.items), xmlText);
});

test('the repository files pass every check', () => {
  const otb = L.otbParse(buf(otbBytes));
  const xml = L.itemsXmlParse(xmlText);
  assert.deepStrictEqual(L.check(otb, xml.items, null, xml.errors, retired), []);
});

test('an edit changes only that value in both files', () => {
  const otb = L.otbParse(buf(otbBytes));
  const xml = L.itemsXmlParse(xmlText);
  const coin = xml.items.find(x => x.id === 3031);
  coin.attributes.find(a => a.key === 'weight').value = '11';
  const coinOtb = otb.items.find(it => L.otbItem.serverId(it) === 3031);
  L.otbItem.setFlag(coinOtb, 3, true);
  L.otbItem.setSpeed(coinOtb, 150);
  const newXml = L.itemsXmlWrite(xml.items).split('\n');
  const oldXml = xmlText.split('\n');
  const diff = newXml.filter((line, i) => line !== oldXml[i]);
  assert.deepStrictEqual(diff, ['\t\t<attribute key="weight" value="11" />']);
  const again = L.otbParse(buf(Buffer.from(L.otbWrite(otb))));
  const coin2 = again.items.find(it => L.otbItem.serverId(it) === 3031);
  assert.ok(L.otbItem.hasFlag(coin2, 3));
  assert.strictEqual(L.otbItem.speed(coin2), 150);
  assert.strictEqual(again.items.length, otb.items.length);
});

test('broken references are reported', () => {
  const otb = L.otbParse(buf(otbBytes));
  const xml = L.itemsXmlParse(xmlText);
  xml.items.find(x => x.id === 2853).attributes.push({ key: 'decayto', value: '65000', children: [] });
  xml.items.find(x => x.id === 3031).attributes.push({ key: 'type', value: 'barrel', children: [] });
  const texts = L.check(otb, xml.items, null, [], retired).map(p => p.id + ' ' + p.level + ' ' + p.text);
  assert.ok(texts.some(t => t.startsWith('2853 error decayto points to item 65000')), texts);
  assert.ok(texts.some(t => t.startsWith('3031 error type "barrel"')), texts);
});

test('a new item gets the next free id and shows the source sprite by disguise', () => {
  const otb = L.otbParse(buf(otbBytes));
  const xml = L.itemsXmlParse(xmlText);
  const next = L.nextFreeId(otb, xml.items);
  const id = L.newItemFrom(otb, xml.items, 3031, 'antigas coin');
  assert.strictEqual(id, next);
  const it = otb.items.find(i => L.otbItem.serverId(i) === id);
  assert.strictEqual(L.otbItem.clientId(it), id);
  const x = xml.items.find(i => i.id === id);
  assert.strictEqual(x.name, 'antigas coin');
  const keys = Object.fromEntries(x.attributes.map(a => [a.key, a.value]));
  assert.strictEqual(keys.disguise, '1');
  assert.strictEqual(keys.disguisetarget, '3031');
  assert.deepStrictEqual(L.check(otb, xml.items, null, [], retired), []);
  const reread = L.otbParse(buf(Buffer.from(L.otbWrite(otb))));
  assert.strictEqual(reread.items.length, otb.items.length);
  const rx = L.itemsXmlParse(L.itemsXmlWrite(xml.items));
  assert.strictEqual(rx.items[rx.items.length - 1].id, id);
});

console.log(passed + ' tests passed');

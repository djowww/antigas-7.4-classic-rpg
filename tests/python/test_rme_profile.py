"""The Remere's Map Editor profile in tools/editors/map-editor/data/antigas must follow data/items and data/monster.

When this fails, rebuild it: python3 tools/editors/map-editor/build/build-rme-profile.py --rme-data <RME 3.7>/data/760
"""
import importlib.util
import json
import re
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROFILE = ROOT / "tools/editors/map-editor/data/antigas"
spec = importlib.util.spec_from_file_location("build_rme_profile", ROOT / "tools/editors/map-editor/build/build-rme-profile.py")
builder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(builder)


class RmeProfileTests(unittest.TestCase):
    def test_items_otb_matches_the_server(self):
        expected, _ = builder.editor_otb(ROOT / "data/items/items.xml", (ROOT / "data/items/items.otb").read_bytes(),
                                         builder.DAT_ITEMS)
        self.assertEqual((PROFILE / "items.otb").read_bytes(), expected,
                         "items.otb changed: rebuild tools/editors/map-editor/data/antigas")

    def test_server_only_items_show_their_disguise(self):
        mapping = builder.server_to_client(PROFILE / "items.otb")
        retired = {e["id"] for e in json.loads((ROOT / "data/items/retired-items.json").read_text(encoding="utf-8"))["ids"]}
        past_dat = {sid for sid, cid in mapping.items() if cid > builder.DAT_ITEMS}
        self.assertEqual(past_dat - retired, set())
        self.assertEqual(mapping[5365], 5302)  # task board

    def test_monsters_match_data_monster(self):
        creatures = ET.parse(PROFILE / "creatures.xml").getroot()
        names = {c.get("name") for c in creatures if c.get("type") == "monster"}
        expected = {line.split('"')[1] for line in builder.monsters_xml(ROOT)}
        self.assertEqual(names, expected, "monsters changed: rebuild tools/editors/map-editor/data/antigas")
        spawned = set(re.findall(r'<monster name="([^"]+)"', (ROOT / "data/world/spawns.xml").read_text(encoding="utf-8")))
        self.assertEqual({n.lower() for n in spawned} - names, set())
        npcs = set(re.findall(r'<npc name="([^"]+)"', (ROOT / "data/world/spawns.xml").read_text(encoding="utf-8")))
        self.assertEqual({n.lower() for n in npcs} - {c.get("name") for c in creatures}, set())

    def test_profile_items_exist(self):
        ids = set(builder.server_to_client(PROFILE / "items.otb"))
        for name in builder.MATERIAL_FILES:
            text = (PROFILE / name).read_text(encoding="utf-8")
            ET.fromstring(text)
            for tag in re.finditer(r"<(item|borderitem|brush|wall|door|alternate)\b[^>]*>", text):
                for attr in ("id", "item", "server_lookid"):
                    m = re.search(r'\b%s="(\d+)"' % attr, tag.group(0))
                    if m and int(m.group(1)) not in ids:
                        self.fail("%s: unknown item in %s" % (name, tag.group(0)))

    def test_every_item_is_in_a_palette(self):
        retired = {e["id"] for e in json.loads((ROOT / "data/items/retired-items.json").read_text(encoding="utf-8"))["ids"]}
        listed = set()
        for name in builder.MATERIAL_FILES:
            text = (PROFILE / name).read_text(encoding="utf-8")
            listed |= {int(i) for i in re.findall(r'\b(?:id|lookid|server_lookid)="(\d+)"', text)}
        ids = set(builder.server_to_client(PROFILE / "items.otb"))
        self.assertEqual(sorted(i for i in ids if i >= 100 and i not in retired and i not in listed), [],
                         "items without a palette: rebuild tools/editors/map-editor/data/antigas")

    def test_disguised_items_show_their_disguise(self):
        mapping = builder.server_to_client(PROFILE / "items.otb")
        self.assertEqual(mapping[1099], 1128)  # mountain: its own sprite is black

    def test_only_the_antigas_tabs(self):
        text = (PROFILE / "tilesets.xml").read_text(encoding="utf-8")
        self.assertEqual(re.findall(r'<tileset name="([^"]*)"', text), builder.TAB_ORDER + ["Monsters", "NPCs"])
        borders = re.search(r'<tileset name="Borders">(.*?)</tileset>', text, re.S).group(1)
        ids = {int(i) for i in re.findall(r'<item id="(\d+)"', borders)}
        border_items = {int(i) for i in re.findall(r'item="(\d+)"', (PROFILE / "borders.xml").read_text(encoding="utf-8"))}
        self.assertEqual(sorted(border_items - ids), [])  # every border of borders.xml is in the Borders tab
        self.assertNotIn(2575, ids)  # carpets are not borders


if __name__ == "__main__":
    unittest.main()

"""Build the Remere's Map Editor profile of Antigas 7.4 (tools/editors/map-editor/data/antigas).

    python3 tools/editors/map-editor/build/build-rme-profile.py --rme-data <RME 3.7>/data/760 [--dat Tibia.dat]

Only needed after adding monsters/NPCs or changing items.otb or items.xml
(tests/python/test_rme_profile.py fails while the profile is out of date).
<RME 3.7>/data/760 comes from the official RME 3.7 download (hjnilsson/rme).

RME's 7.60 brushes, borders and walls use the old TFS server ids (gold coin 2148);
this server uses the client ids (gold coin 3031), so every id is translated through
RME's own 7.60 items.otb. The profile also gets:
  - items.otb: this repository's file, except that items with a disguise show the
    sprite of their disguisetarget (and quest chests count as containers);
  - creatures.xml with the monsters of data/monster and the NPCs of data/npc;
  - 14 tabs (TAB_ORDER) holding every server item: the 7.60 brushes and items folded
    into them, the rest sorted by name and flags.
items.xml is not stored: the editor reads data/items/items.xml of the repository.
"""
import argparse
import json
import re
import struct
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

MATERIAL_FILES = ("borders.xml", "grounds.xml", "walls.xml", "doodads.xml", "tilesets.xml")
EDITOR_GROUPS = (0, 1, 2, 11, 12)  # none, ground, container, splash, fluid
DAT_ITEMS = 5305  # items in the client's Tibia.dat (7.72, signature 0x439D5A33)
ROOT = Path(__file__).resolve().parents[4]
HERE = Path(__file__).resolve().parent


# ---------------------------------------------------------------- OTB

def otb_parse(raw):
    """Return the root node of an OTB file: {"type", "props": bytearray, "children": [...]}."""
    pos, stack, root = 4, [], None
    while pos < len(raw):
        byte = raw[pos]
        pos += 1
        if byte == 0xFE:
            node = {"type": raw[pos], "props": bytearray(), "children": []}
            pos += 1
            if stack:
                stack[-1]["children"].append(node)
            else:
                root = node
            stack.append(node)
        elif byte == 0xFF:
            stack.pop()
        else:
            if byte == 0xFD:
                byte = raw[pos]
                pos += 1
            stack[-1]["props"].append(byte)
    return root


def otb_write(root):
    out = bytearray(4)

    def esc(data):
        for b in data:
            if b in (0xFD, 0xFE, 0xFF):
                out.append(0xFD)
            out.append(b)

    def node(n):
        out.append(0xFE)
        out.append(n["type"])
        esc(n["props"])
        for c in n["children"]:
            node(c)
        out.append(0xFF)

    node(root)
    return bytes(out)


def item_attrs(props):
    """flags, {attr: (offset_of_value, bytes)} of an item node."""
    attrs, at = {}, 4
    while at < len(props):
        attr, size = props[at], struct.unpack_from("<H", props, at + 1)[0]
        attrs[attr] = (at + 3, bytes(props[at + 3:at + 3 + size]))
        at += 3 + size
    return attrs


def server_to_client(otb_path):
    mapping = {}
    for item in otb_parse(Path(otb_path).read_bytes())["children"]:
        attrs = item_attrs(item["props"])
        if 0x10 in attrs and 0x11 in attrs:
            mapping[struct.unpack("<H", attrs[0x10][1])[0]] = struct.unpack("<H", attrs[0x11][1])[0]
    return mapping


def dat_item_count(dat_path):
    return struct.unpack_from("<H", Path(dat_path).read_bytes(), 4)[0]


# ---------------------------------------------------------------- profile

def editor_otb(items_xml, otb_bytes, max_client_id):
    """items.otb for the editor: an item with disguise="1" shows the sprite of its
    disguisetarget, as the server sends that id to the client (networkmessage.cpp).
    Covers the mountain 1099 (drawn as 1128; its own sprite is black) and server-only
    ids past the DAT such as the task board 5365."""
    disguise, chests = {}, set()
    for node in ET.parse(items_xml).getroot().iter("item"):
        keys = {a.get("key", "").lower(): a.get("value") for a in node.findall("attribute")}
        if keys.get("type", "").lower() in ("chest", "container") and node.get("id"):
            chests.add(int(node.get("id")))
        if keys.get("disguise", "0") not in ("0", "") and keys.get("disguisetarget"):
            disguise[int(node.get("id"))] = int(keys["disguisetarget"])
    root = otb_parse(otb_bytes)
    changed = []
    for item in root["children"]:
        # RME's OTB 3 reader only knows the none/ground/container/splash/fluid groups
        # and warns once per weapon, armor, key or field item; they draw the same.
        if item["type"] not in EDITOR_GROUPS:
            item["type"] = 0
        attrs = item_attrs(item["props"])
        sid = struct.unpack("<H", attrs[0x10][1])[0]
        # quest chests disguised as a hole or a loose board (2555, 2556) are ground in the
        # server's otb; as ground RME would make them the tile ground and drop their contents
        if sid in chests and item["type"] != 2:
            item["type"] = 2
        if 0x11 not in attrs:
            continue
        offset, value = attrs[0x11]
        cid = struct.unpack("<H", value)[0]
        if disguise.get(sid, 0) and disguise[sid] <= max_client_id and disguise[sid] != cid:
            struct.pack_into("<H", item["props"], offset, disguise[sid])
            changed.append(sid)
    return otb_write(root), changed


def translate_materials(src_dir, dst_dir, sid_to_cid, our_ids):
    """Copy RME's 7.60 materials translating item ids; return the client ids used."""
    used, dropped = set(), set()
    id_attrs = ("id", "item", "server_lookid", "lookitem")

    def tr(value):
        cid = sid_to_cid.get(int(value))
        if cid is None or cid not in our_ids:
            dropped.add(int(value))
            return None
        used.add(cid)
        return str(cid)

    def fix_tag(match):
        # no ground_equivalent: with it RME skips saving the ground under such a border,
        # and the Antigas map keeps both (swamp 4680-4690 under swamp borders 4875-4880)
        tag = re.sub(r'\s+ground_equivalent="\d+"', "", match.group(0))
        name = re.match(r"<\s*([A-Za-z_]+)", tag).group(1).lower()
        # border ids inside brushes and borders.xml are border numbers, not items
        skip_id = name in ("border", "specific", "match_border", "replace_border", "creature", "tileset")
        r = re.search(r'\bfromid="(\d+)"\s+toid="(\d+)"', tag)
        if r and name == "item":
            ids = [tr(i) for i in range(int(r.group(1)), int(r.group(2)) + 1)]
            ids = [i for i in ids if i]
            return "\n".join('<item id="%s"/>' % i for i in ids) if ids else "<!-- dropped range -->"
        for attr in id_attrs:
            if attr == "id" and skip_id:
                continue
            m = re.search(r'\b%s="(\d+)"' % attr, tag)
            if m:
                new = tr(m.group(1))
                if new is None and tag.endswith("/>"):
                    return None
                if new is None:
                    # a brush or wall whose look item is unknown: drop only that attribute
                    tag = tag[:m.start()].rstrip() + tag[m.end():]
                    continue
                tag = tag[:m.start(1)] + new + tag[m.end(1):]
        return tag

    for name in MATERIAL_FILES:
        text = (src_dir / name).read_text(encoding="utf-8", errors="replace").replace("\r\n", "\n")
        out = []
        pos = 0
        for m in re.finditer(r"<[A-Za-z_][^<>]*>", text):
            out.append(text[pos:m.start()])
            new = fix_tag(m)
            if new is None:
                # unknown item: drop a self-closing tag, keep a container tag untouched
                out.append("" if m.group(0).endswith("/>") else m.group(0))
            else:
                out.append(new)
            pos = m.end()
        out.append(text[pos:])
        (dst_dir / name).write_text("".join(out), encoding="utf-8")
    return used, dropped


def monsters_xml(repo):
    rows, seen = [], set()
    for path in sorted((repo / "data/monster").glob("*.xml")):
        try:
            node = ET.parse(path).getroot()
        except ET.ParseError:
            continue
        look = node.find("look")
        if look is None or not node.get("name"):
            continue
        name = node.get("name").lower()
        if name in seen:  # e.g. larva.xml and larva2.xml: RME keeps one creature per name
            continue
        seen.add(name)
        if look.get("typeex") and look.get("typeex") != "0":
            rows.append('\t<creature name="%s" type="monster" lookitem="%s"/>' % (name, look.get("typeex")))
        else:
            rows.append('\t<creature name="%s" type="monster" looktype="%s" lookhead="%s" lookbody="%s" '
                        'looklegs="%s" lookfeet="%s"/>' % (name, look.get("type", "0"), look.get("head", "0"),
                                                          look.get("body", "0"), look.get("legs", "0"),
                                                          look.get("feet", "0")))
    return rows


def npcs_xml(repo):
    """NPCs from data/npc/*.npc (file name, as spawns.xml uses it, and the Outfit line), so spawns.xml loads without missing creatures."""
    rows = []
    for path in sorted((repo / "data/npc").glob("*.npc")):
        text = path.read_text(encoding="latin-1")
        name = re.search(r'^Name\s*=\s*"([^"]+)"', text, re.M)
        outfit = re.search(r'^Outfit\s*=\s*\((\d+)\s*,\s*([\d-]+)\)', text, re.M)
        if not name or not outfit:
            continue
        look, colors = int(outfit.group(1)), outfit.group(2).split("-")
        if look == 0:
            rows.append('\t<creature name="%s" type="npc" lookitem="%s"/>' % (path.stem.lower(), colors[0]))
        else:
            colors = (colors + ["0"] * 4)[:4]
            rows.append('\t<creature name="%s" type="npc" looktype="%d" lookhead="%s" lookbody="%s" '
                        'looklegs="%s" lookfeet="%s"/>' % ((path.stem.lower(), look) + tuple(colors)))
    return rows


NATURE = re.compile(r"\b(tree|bush|plant|flower|stone|rock|grass|fern|mushroom|cactus|palm|reed|"
                    r"branch|trunk|stump|bamboo|vine|moss|lily|blossom|cave|stalagmite|crystal|"
                    r"coral|shell|seaweed|swamp|jungle|willow|dead|skull|bones?)\b", re.I)
WALLS = re.compile(r"\b(wall|fence|railing|window|door|gate|archway|pillar|column|bars|"
                   r"palisade|parapet|roof|ramp|stairs?|ladder)\b", re.I)


NOT_BORDERS = re.compile(r"carpet|fur\b|rug\b", re.I)


def antigas_borders(items_xml, editor_otb_path, borders_xml, tilesets, retired):
    """One tab with only the borders: the border items of borders.xml, every item the client
    draws as a ground border (top order 1, carpets and furs aside) and the 7.60 "Borders
    normal/solid" tilesets. Loose border pieces come first, then the grounds that are drawn
    as a border (solid borders)."""
    names = {int(n.get("id")): n.get("name") or "" for n in ET.parse(items_xml).getroot().iter("item")
             if n.get("id")}
    otb = {}
    for item in otb_parse(Path(editor_otb_path).read_bytes())["children"]:
        attrs = item_attrs(item["props"])
        if 0x10 in attrs:
            top = attrs[0x2B][1][0] if 0x2B in attrs else None
            otb[struct.unpack("<H", attrs[0x10][1])[0]] = (item["type"], top)
    ids = {int(i) for i in re.findall(r'item="(\d+)"', Path(borders_xml).read_text(encoding="utf-8"))}
    ids |= {sid for sid, (_, top) in otb.items() if top == 1 and not NOT_BORDERS.search(names.get(sid, ""))}
    for name in ("Borders normal", "Borders solid"):
        m = re.search(r'<tileset name="%s">(.*?)</tileset>' % name, tilesets, re.S)
        if m:
            ids |= {int(i) for i in re.findall(r'<item id="(\d+)"', m.group(1))}
    ids = {i for i in ids if i in otb and i >= 100 and i not in retired}
    order = []  # borders.xml order keeps each border set together
    for i in re.findall(r'item="(\d+)"', Path(borders_xml).read_text(encoding="utf-8")):
        if int(i) in ids and int(i) not in order:
            order.append(int(i))
    loose = order + sorted(i for i in ids if otb[i][0] != 1 and i not in order)
    solid = sorted(i for i in ids if otb[i][0] == 1 and i not in order)
    return loose + solid


def antigas_tilesets(items_xml, editor_otb_path, listed, retired):
    """Every Antigas item in a palette. Grounds all go to the Terrain palette; items the
    7.60 tilesets do not list are sorted into Doodad and Item palette groups."""
    info = {}
    for node in ET.parse(items_xml).getroot().iter("item"):
        if not node.get("id"):
            continue
        keys = {a.get("key", "").lower(): (a.get("value") or "").lower() for a in node.findall("attribute")}
        info[int(node.get("id"))] = (node.get("name") or "", keys)
    otb = {}
    for item in otb_parse(Path(editor_otb_path).read_bytes())["children"]:
        attrs = item_attrs(item["props"])
        if 0x10 in attrs:
            flags = struct.unpack_from("<I", item["props"], 0)[0]
            otb[struct.unpack("<H", attrs[0x10][1])[0]] = (item["type"], flags)
    out = {k: [] for k in ("grounds", "walls", "nature", "deco", "corpses", "weapons", "equip",
                           "containers", "runes", "other")}
    for sid in sorted(otb):
        if sid < 100 or sid in retired:
            continue
        group, flags = otb[sid]
        name, keys = info.get(sid, ("", {}))
        if group == 1:
            out["grounds"].append(sid)  # all of them, also the ones inside 7.60 brushes
            continue
        if sid in listed:
            continue
        pickup = bool(flags & 0x20) or "weight" in keys
        if keys.get("type") == "rune":
            out["runes"].append(sid)
        elif pickup and (keys.get("weapontype") or keys.get("slottype") in ("twohanded", "ammo")):
            out["weapons"].append(sid)
        elif pickup and keys.get("slottype"):
            out["equip"].append(sid)
        elif keys.get("type") in ("container", "chest", "depot", "mailbox") or group == 2:
            out["containers"].append(sid)
        elif pickup:
            out["other"].append(sid)
        elif "corpse" in keys or name.lower().startswith(("dead ", "slain ", "remains")):
            out["corpses"].append(sid)
        elif WALLS.search(name):
            out["walls"].append(sid)
        elif NATURE.search(name):
            out["nature"].append(sid)
        else:
            out["deco"].append(sid)
    return [
        ("Antigas - All grounds", "terrain_and_raw", out["grounds"]),
        ("Antigas - Walls and doors", "doodad_and_raw", out["walls"]),
        ("Antigas - Nature", "doodad_and_raw", out["nature"]),
        ("Antigas - Decoration", "doodad_and_raw", out["deco"]),
        ("Antigas - Corpses", "doodad_and_raw", out["corpses"]),
        ("Antigas - Weapons", "items_and_raw", out["weapons"]),
        ("Antigas - Equipment", "items_and_raw", out["equip"]),
        ("Antigas - Containers", "items_and_raw", out["containers"]),
        ("Antigas - Runes", "items_and_raw", out["runes"]),
        ("Antigas - Other items", "items_and_raw", out["other"]),
    ]


# 7.60 tilesets -> the few Antigas tabs (anything left out is re-sorted by antigas_tilesets)
TAB_OF_TILESET = {
    "Grounds": "Grounds", "Cave": "Nature", "Snow": "Nature", "Nature": "Nature", "Mountains": "Nature",
    "Sea": "Nature", "Borders solid": "Borders", "Borders normal": "Borders",
    "Architecture": "Walls, doors and roofs", "Walls and Railings": "Walls, doors and roofs",
    "Roofs": "Walls, doors and roofs", "Pyramid": "Walls, doors and roofs",
    "Stairs": "Stairs and holes", "Stairs / Ramps / Ladders": "Stairs and holes", "Hidden-path": "Stairs and holes",
    "Town": "Exterior", "Exterior": "Exterior", "Bridges": "Exterior", "Boats": "Exterior",
    "Interior": "Interior", "Hangables": "Interior", "Statues": "Interior", "Furniture kits": "Interior",
    "Special Fields": "Fields and splashes", "Special Tiles": "Fields and splashes", "Magic Fields": "Fields and splashes",
    "Fields": "Fields and splashes", "Splash": "Fields and splashes", "Trash": "Fields and splashes",
    "Corpses": "Corpses",
    "Weapons": "Weapons", "Shields": "Weapons", "Equipment": "Equipment", "Containers": "Containers",
    "Runes": "Runes", "Tools": "Tools and other items", "Valuables": "Tools and other items",
    "Ornaments": "Tools and other items", "Trinkets": "Tools and other items", "Writables": "Tools and other items",
    "Food": "Tools and other items", "Collectables": "Tools and other items",
}
TAB_OF_ANTIGAS = {
    "Antigas - All grounds": "Grounds", "Antigas - Borders": "Borders",
    "Antigas - Walls and doors": "Walls, doors and roofs", "Antigas - Nature": "Nature",
    "Antigas - Decoration": "Interior", "Antigas - Corpses": "Corpses", "Antigas - Weapons": "Weapons",
    "Antigas - Equipment": "Equipment", "Antigas - Containers": "Containers", "Antigas - Runes": "Runes",
    "Antigas - Other items": "Tools and other items",
}
TAB_ORDER = ["Grounds", "Borders", "Walls, doors and roofs", "Stairs and holes", "Nature", "Exterior",
             "Interior", "Fields and splashes", "Corpses", "Weapons", "Equipment", "Containers", "Runes",
             "Tools and other items"]
TERRAIN_TABS = ("Grounds", "Borders", "Walls, doors and roofs", "Stairs and holes")
ITEM_TABS = ("Weapons", "Equipment", "Containers", "Runes", "Tools and other items")
STAIRS = re.compile(r"hole|ladder|trapdoor|stair|ramp|rope|pitfall|pickhole", re.I)
SECTIONS = r"terrain_and_raw|doodad_and_raw|items_and_raw|terrain|doodad|items|raw"


def brush_types(dst):
    types = {}
    for f in ("grounds.xml", "walls.xml", "doodads.xml"):
        text = (dst / f).read_text(encoding="utf-8", errors="replace")
        for m in re.finditer(r'<brush\b[^>]*\bname="([^"]*)"[^>]*\btype="([^"]*)"', text):
            types.setdefault(m.group(1), m.group(2))
    return types


def parse_tilesets(text):
    """[(tileset, section, [entry lines])] of a tilesets.xml"""
    out = []
    for ts in re.finditer(r'<tileset name="([^"]*)">(.*?)</tileset>', text, re.S):
        for sec in re.finditer(r"<(%s)>(.*?)</\1>" % SECTIONS, ts.group(2), re.S):
            entries = re.findall(r"<(?:brush|item)\b[^>]*/>", sec.group(2))
            out.append((ts.group(1), sec.group(1), entries))
    return out


def merge_tabs(old_sections, antigas_groups, btypes):
    """Fold the 7.60 tilesets and the Antigas groups into TAB_ORDER tabs."""
    tabs = {name: {} for name in TAB_ORDER}
    seen = {name: set() for name in TAB_ORDER}

    def put(tab, section, entry):
        # one palette per tab: brushes in terrain/doodad, loose items in the tab's *_and_raw section
        if entry.startswith("<brush"):
            section = "terrain" if tab in TERRAIN_TABS else "doodad"
        elif tab in TERRAIN_TABS:
            section = "terrain_and_raw"
        elif tab in ITEM_TABS:
            section = "items_and_raw"
        else:
            section = "doodad_and_raw"
        key = re.search(r'(?:name|id)="([^"]*)"', entry).group(0)
        if key in seen[tab]:
            return
        seen[tab].add(key)
        tabs[tab].setdefault(section, []).append(entry)

    for name, section, ids in antigas_groups:  # Antigas lists first: they hold the wanted order
        if TAB_OF_ANTIGAS[name] == "Borders":
            for i in ids:
                put("Borders", section, '<item id="%d"/>' % i)
    for tileset, section, entries in old_sections:
        for entry in entries:
            brush = re.search(r'<brush name="([^"]*)"', entry)
            if brush and section == "terrain":
                kind = btypes.get(brush.group(1), "")
                if kind == "wall":
                    tab = "Walls, doors and roofs"
                elif STAIRS.search(brush.group(1)) or tileset == "Stairs":
                    tab = "Stairs and holes"
                else:
                    tab = "Grounds"
            else:
                tab = TAB_OF_TILESET.get(tileset)
            if tab:
                put(tab, section, entry)
    for name, section, ids in antigas_groups:
        for i in ids:
            put(TAB_OF_ANTIGAS[name], section, '<item id="%d"/>' % i)
    lines = []
    for tab in TAB_ORDER:
        if not tabs[tab]:
            continue
        lines.append('\t<tileset name="%s">' % tab)
        for section, entries in sorted(tabs[tab].items(), key=lambda kv: kv[0] not in ("terrain", "doodad")):
            lines += ["\t\t<%s>" % section] + ["\t\t\t" + e for e in entries] + ["\t\t</%s>" % section]
        lines.append("\t</tileset>")
    return lines, {t: sum(len(v) for v in tabs[t].values()) for t in TAB_ORDER}


def build_profile(src, dst, repo, max_cid):
    if not (src / "items.otb").is_file():
        sys.exit("items.otb of RME's data/760 was not found in %s" % src)
    dst.mkdir(parents=True, exist_ok=True)

    items_otb = repo / "data/items/items.otb"
    items_xml = repo / "data/items/items.xml"
    otb, disguised = editor_otb(items_xml, items_otb.read_bytes(), max_cid)
    (dst / "items.otb").write_bytes(otb)

    our_ids = set(server_to_client(dst / "items.otb"))
    used, dropped = translate_materials(src, dst, server_to_client(src / "items.otb"), our_ids)

    # palettes: monsters from data/monster, and items the 7.60 tilesets never list
    creatures = monsters_xml(repo)
    monster_names = {re.search(r'name="([^"]+)"', c).group(1) for c in creatures}
    # RME keys creatures by name: an NPC file named like a monster (beholder.npc) stays a monster there
    npcs = [c for c in npcs_xml(repo) if re.search(r'name="([^"]+)"', c).group(1) not in monster_names]
    (dst / "creatures.xml").write_text("<creatures>\n" + "\n".join(creatures + npcs) + "\n</creatures>\n",
                                       encoding="utf-8")
    names = [re.search(r'name="([^"]+)"', c).group(1) for c in creatures]
    npc_names = [re.search(r'name="([^"]+)"', c).group(1) for c in npcs]
    retired = set()
    retired_json = repo / "data/items/retired-items.json"
    if retired_json.is_file():
        data = json.loads(retired_json.read_text(encoding="utf-8"))
        retired = {entry["id"] for entry in data.get("ids", [])}
    tilesets = (dst / "tilesets.xml").read_text(encoding="utf-8")
    tilesets = re.sub(r"\s*<creatures>.*?</creatures>", "", tilesets, flags=re.S)
    # 7.60 creature tilesets lose their creatures above: drop the empty ones
    tilesets = re.sub(r'\s*<tileset name="[^"]*">\s*</tileset>', "", tilesets)
    old_sections = parse_tilesets(tilesets)
    kept = [x for x in old_sections if x[0] in TAB_OF_TILESET]
    listed = {int(i) for _, _, entries in kept for e in entries for i in re.findall(r'<item id="(\d+)"', e)}
    for f in ("grounds.xml", "walls.xml", "doodads.xml", "borders.xml"):  # items reached through a brush
        listed |= {int(i) for i in re.findall(r'\b(?:id|item|lookid|server_lookid)="(\d+)"',
                                              (dst / f).read_text(encoding="utf-8", errors="replace"))}
    groups = antigas_tilesets(items_xml, dst / "items.otb", listed, retired)
    groups.insert(1, ("Antigas - Borders", "terrain_and_raw",
                      antigas_borders(items_xml, dst / "items.otb", dst / "borders.xml", tilesets, retired)))
    block, sizes = merge_tabs(kept, groups, brush_types(dst))
    block += ['\t<tileset name="Monsters">', "\t\t<creatures>"] + \
             ['\t\t\t<creature name="%s"/>' % n for n in names] + ["\t\t</creatures>", "\t</tileset>",
             '\t<tileset name="NPCs">', "\t\t<creatures>"] + \
             ['\t\t\t<creature name="%s"/>' % n for n in npc_names] + ["\t\t</creatures>", "\t</tileset>"]
    tilesets = "<materials>\n" + "\n".join(block) + "\n</materials>\n"
    extra = [i for _, _, ids in groups[2:] for i in ids]
    summary = ", ".join("%s %d" % (n, c) for n, c in sizes.items())
    (dst / "tilesets.xml").write_text(tilesets, encoding="utf-8")

    materials = (src / "materials.xml").read_text(encoding="utf-8", errors="replace")
    (dst / "materials.xml").write_text(materials.replace("\r\n", "\n"), encoding="utf-8")
    print("Antigas palettes: " + summary)
    print("Profile %s: %d items, %d monsters, %d items added to Antigas palettes, "
          "%d NPCs, %d RME ids without an Antigas item, %d items shown by their disguise"
          % (dst, len(our_ids), len(names), len(extra), len(npc_names), len(dropped), len(disguised)))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--rme-data", required=True, help="RME's data/760 folder (from RME 3.7)")
    ap.add_argument("--dat", help="client Tibia.dat, to read its item count (default %d)" % DAT_ITEMS)
    ap.add_argument("--out", default=str(HERE.parent / "data" / "antigas"))
    args = ap.parse_args()
    max_cid = dat_item_count(args.dat) if args.dat else DAT_ITEMS
    build_profile(Path(args.rme_data), Path(args.out), ROOT, max_cid)


if __name__ == "__main__":
    main()

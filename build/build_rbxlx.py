#!/usr/bin/env python3
"""
Build MineAMountain.rbxlx - a Roblox place file you can double-click to open in
Studio.

The valley, camp, mountain, summit flag and HUD are all created at run time by
the three scripts below, so the place file only has to carry the scripts. That
keeps it small and means the exact same source works three ways:

  1. Open MineAMountain.rbxlx in Studio and press Play.
  2. Sync with Rojo (`rojo serve`, then Plugins -> Rojo -> Connect).
  3. Paste the three scripts into an existing place by hand.

Run from anywhere:
  python build/build_rbxlx.py
"""

from __future__ import annotations

import pathlib
import sys
from xml.dom import minidom

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "MineAMountain.rbxlx"

SOURCES = {
    "Shared": ("ModuleScript", ROOT / "src/ReplicatedStorage/Shared.luau"),
    "Main": ("Script", ROOT / "src/ServerScriptService/Main.server.luau"),
    "Client": ("LocalScript", ROOT / "src/StarterPlayer/StarterPlayerScripts/Client.client.luau"),
}

HEADER = (
    '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
    'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
    'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n'
    "\t<External>null</External>\n"
    "\t<External>nil</External>\n"
)

COUNTER = [0]


def ref() -> str:
    COUNTER[0] += 1
    return f"RBX{COUNTER[0]:X}"


def source_of(name: str) -> str:
    _, path = SOURCES[name]
    if not path.exists():
        raise SystemExit(f"missing source: {path}")
    text = path.read_text(encoding="utf-8")
    if "]]>" in text:
        raise SystemExit(f"{path.name} contains ']]>' which breaks CDATA wrapping")
    return text


def script_item(class_name: str, name: str) -> str:
    src = source_of(name)
    return (
        f'\t\t<Item class="{class_name}" referent="{ref()}">\n'
        "\t\t\t<Properties>\n"
        f'\t\t\t\t<string name="Name">{name}</string>\n'
        f'\t\t\t\t<ProtectedString name="Source"><![CDATA[{src}]]></ProtectedString>\n'
        "\t\t\t</Properties>\n"
        "\t\t</Item>\n"
    )


def container(class_name: str, name: str, children: str = "") -> str:
    out = f'\t<Item class="{class_name}" referent="{ref()}">\n'
    out += "\t\t<Properties>\n"
    out += f'\t\t\t<string name="Name">{name}</string>\n'
    out += "\t\t</Properties>\n"
    out += children
    out += "\t</Item>\n"
    return out


def build() -> str:
    COUNTER[0] = 0
    services = []

    # Workspace, Lighting and StarterGui stay empty on purpose: the server and
    # client build everything at run time. Studio, Rojo and a published place
    # then all follow the exact same code path.
    services.append(container("Workspace", "Workspace"))
    services.append(container("Lighting", "Lighting"))
    services.append(
        container("ReplicatedStorage", "ReplicatedStorage", script_item("ModuleScript", "Shared"))
    )
    services.append(
        container("ServerScriptService", "ServerScriptService", script_item("Script", "Main"))
    )
    services.append(
        container(
            "StarterPlayer",
            "StarterPlayer",
            container(
                "StarterPlayerScripts",
                "StarterPlayerScripts",
                script_item("LocalScript", "Client"),
            ),
        )
    )
    services.append(container("StarterGui", "StarterGui"))

    xml = HEADER + "".join(services) + "</roblox>\n"
    minidom.parseString(xml.encode("utf-8"))
    return xml


def verify(xml: str) -> None:
    """Check that every embedded script source is byte-identical to its file."""
    doc = minidom.parseString(xml.encode("utf-8"))
    items = doc.getElementsByTagName("Item")
    scripts = 0
    for item in items:
        name = None
        source = None
        # Only look at this item's own <Properties> block, not nested scripts.
        for child in item.childNodes:
            if child.nodeType != child.ELEMENT_NODE or child.tagName != "Properties":
                continue
            for prop in child.childNodes:
                if prop.nodeType != prop.ELEMENT_NODE:
                    continue
                prop_name = prop.getAttribute("name")
                if prop.tagName == "string" and prop_name == "Name":
                    name = prop.firstChild.data if prop.firstChild else ""
                elif prop.tagName == "ProtectedString" and prop_name == "Source":
                    source = prop.firstChild.data if prop.firstChild else ""
        if name in SOURCES and source is not None:
            _, path = SOURCES[name]
            expected = path.read_text(encoding="utf-8")
            # XML parsing normalises CRLF to LF; compare after the same normalisation.
            if source.replace("\r\n", "\n") != expected.replace("\r\n", "\n"):
                raise SystemExit(f"embedded source for {name} does not match {path}")
            scripts += 1
    if scripts != len(SOURCES):
        raise SystemExit(f"expected {len(SOURCES)} embedded scripts, found {scripts}")


def main() -> int:
    xml = build()
    verify(xml)
    OUT.write_text(xml, encoding="utf-8")
    size = OUT.stat().st_size
    print(f"wrote {OUT.name} ({size / 1024:.1f} KB, {COUNTER[0]} services/scripts, verified)")
    return 0


if __name__ == "__main__":
    sys.exit(main())

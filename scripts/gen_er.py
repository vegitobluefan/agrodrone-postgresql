
"""Render the ER diagram from a PostgreSQL catalog export, with no external renderer."""
import json
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

DOCS = Path("docs")
LANES = (
    ("farm", "crop", "pilot", "drone"),
    ("field", "flight", "drone_maintenance"),
    ("field_zone", "image_record", "ground_inspection"),
    ("issue_type", "observation", "agronomist"),
    ("task_observation", "action_task", "action_type", "task_status_history"),
)


def flags(column):
    return [flag.upper() for flag in ("pk", "fk", "uk") if column[flag]]


def mermaid_type(column):
    return column["type"].replace("timestamp with time zone", "timestamptz").replace(",", "_")


def attribute_line(column):
    tags = ", ".join(flags(column))
    optional = ' "NULL"' if column["nullable"] else ""
    return f'        {mermaid_type(column)} {column["name"]} {tags}'.rstrip() + optional


def edge_line(link):
    left = "|o" if link["optional"] else "||"
    stroke = "--" if link["identifying"] else ".."
    right = "o|" if link["single_child"] else "o{"
    description = ",".join(link["columns"]) + " → " + ",".join(link["parent_columns"])
    return f'    {link["parent"]} {left}{stroke}{right} {link["child"]} : "{description}"'


def draw_mermaid(columns, links):
    lines = ["erDiagram"]
    for table, fields in sorted(columns.items()):
        lines.append(f"    {table} {{")
        lines.extend(attribute_line(column) for column in fields)
        lines.append("    }")
    lines.extend(edge_line(link) for link in links)
    return "\n".join(lines) + "\n"


def draw_svg(columns, links, overview):
    lanes = [[name for name in lane if name in columns] for lane in LANES]
    known = {name for lane in lanes for name in lane}
    if known != set(columns):
        lanes.append(sorted(set(columns) - known))
    card_width, spacing, margin = 274, 84, 36
    row_size, header = 20, 32
    locations = {}
    bottoms = []
    for lane_index, lane in enumerate(lanes):
        x, y = margin + (card_width + spacing) * lane_index, 105
        for table in lane:
            height = header + row_size * len(columns[table]) + 13
            locations[table] = (x, y, height, lane_index)
            y += height + 66
        bottoms.append(y)
    width = 2 * margin + (card_width + spacing) * len(lanes) - spacing
    height = max(bottoms, default=190)
    svg = ET.Element("svg", xmlns="http://www.w3.org/2000/svg", viewBox=f"0 0 {width} {height}",
                     width=str(width), height=str(height), role="img")
    ET.SubElement(svg, "title").text = "Агродрон — обзор связей" if overview else "Агродрон — схема PostgreSQL"
    ET.SubElement(svg, "desc").text = "ER-диаграмма из каталога PostgreSQL. Связи подписаны кратностями и FK."
    ET.SubElement(svg, "style").text = """
        .title {font:700 29px sans-serif;fill:#12372a}
        .legend {font:15px sans-serif;fill:#294d40}
        .name {font:700 16px monospace;fill:#fff}
        .attribute {font:13px monospace;fill:#163a2e}
        .optional {fill:#566b61}
        .edge {fill:none;stroke-width:1.55;opacity:.73}
        .cardinality {font:700 11px sans-serif;paint-order:stroke;stroke:#f5f8f6;stroke-width:3}
    """
    ET.SubElement(svg, "rect", x="0", y="0", width=str(width), height=str(height), fill="#f5f8f6")
    ET.SubElement(svg, "text", x="35", y="47", attrib={"class": "title"}).text = svg.find("title").text
    ET.SubElement(svg, "text", x="36", y="75", attrib={"class": "legend"}).text = (
        "PK — первичный ключ · FK — внешний ключ · UK — уникальность · кратности указаны на концах связей"
    )
    palette = ("#267258", "#4060a0", "#8e5626", "#745298", "#a14757")
    ports = {}
    cardinalities = []
    for link in links:
        parent, child = link["parent"], link["child"]
        px, py, ph, pl = locations[parent]
        cx, cy, ch, cl = locations[child]
        parent_right = cl >= pl
        child_right = cl <= pl
        for table, right in ((parent, parent_right), (child, child_right)):
            ports[table, right] = ports.get((table, right), 0) + 1
        sy = py + min(9 + ports[parent, parent_right] * 14, ph - 10)
        ey = cy + min(9 + ports[child, child_right] * 14, ch - 10)
        sx = px + (card_width if parent_right else 0)
        ex = cx + (card_width if child_right else 0)
        mx = sx + (ex - sx) * .5 if pl != cl else sx + 37 + 4 * (ports[parent, parent_right] % 4)
        color = palette[pl % len(palette)]
        start, stop = ("0..1" if link["optional"] else "1"), ("0..1" if link["single_child"] else "0..*")
        group = ET.SubElement(svg, "g", {
            "data-fk": link["name"], "data-parent": parent, "data-child": child,
            "data-columns": ",".join(link["columns"]), "data-parent-columns": ",".join(link["parent_columns"]),
            "data-parent-count": start, "data-child-count": stop,
        })
        ET.SubElement(group, "title").text = edge_line(link).strip()
        ET.SubElement(group, "path", {
            "d": f"M {sx} {sy} C {mx} {sy}, {mx} {ey}, {ex} {ey}",
            "stroke": color, "class": "edge",
            **({} if link["identifying"] else {"stroke-dasharray": "5 3"}),
        })
        cardinalities.extend(((sx, sy, parent_right, start, color), (ex, ey, child_right, stop, color)))
    for table, (x, y, height_card, lane) in locations.items():
        group = ET.SubElement(svg, "g", {"data-table": table})
        ET.SubElement(group, "rect", x=str(x), y=str(y), width=str(card_width), height=str(height_card),
                      rx="7", fill="#ffffff", stroke="#c6d9cd")
        ET.SubElement(group, "rect", x=str(x), y=str(y), width=str(card_width), height=str(header),
                      rx="7", fill=palette[lane % len(palette)])
        ET.SubElement(group, "text", x=str(x+11), y=str(y+21), attrib={"class": "name"}).text = table
        for row, column in enumerate(columns[table]):
            label = " ".join(flags(column))
            node = ET.SubElement(group, "text", {
                "x": str(x+11), "y": str(y+header+20+row*row_size),
                "class": "attribute optional" if column["nullable"] else "attribute",
                "data-column": column["name"],
            })
            shortened = mermaid_type(column).replace("character varying", "varchar").replace("_", ",")
            node.text = f'{column["name"]}  {shortened}'
            if label:
                ET.SubElement(node, "tspan", {"x": str(x+card_width-9), "text-anchor": "end",
                                             "fill": "#406957", "font-size": "11"}).text = label
    for x, y, right, value, color in cardinalities:
        ET.SubElement(svg, "text", {
            "x": str(x + (5 if right else -5)), "y": str(y-4),
            "class": "cardinality", "text-anchor": "start" if right else "end", "fill": color,
        }).text = value
    ET.indent(svg)
    return ET.tostring(svg, encoding="unicode") + "\n"


def main():
    catalog = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8-sig"))
    all_columns = {name: [] for name in catalog["relations"]}
    for column in catalog["attributes"]:
        all_columns[column["relation"]].append(column)
    DOCS.mkdir(exist_ok=True)
    for name, overview in (("er", False), ("er_overview", True)):
        columns = {table: [c for c in fields if not overview or c["pk"] or c["fk"]]
                   for table, fields in all_columns.items()}
        (DOCS / f"{name}.mmd").write_text(draw_mermaid(columns, catalog["links"]), encoding="utf-8", newline="\n")
        (DOCS / f"{name}.svg").write_text(draw_svg(columns, catalog["links"], overview), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()


"""Compare diagram tables, columns, key flags and FK edges with the live catalog."""
import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

def attribute_signature(column):
    kind = column["type"].replace("timestamp with time zone", "timestamptz").replace(",", "_")
    keys = tuple(key for key in ("PK", "FK", "UK") if column[key.lower()])
    return kind, column["name"], keys, column["nullable"]


def parse_attribute(line):
    kind, name, *rest = line.split()
    nullable = bool(rest and rest[-1] == '"NULL"')
    keys = rest[:-1] if nullable else rest
    return kind, name, tuple(key.rstrip(",") for key in keys), nullable


def link_signature(link):
    notation = ("|o" if link["optional"] else "||") + ("--" if link["identifying"] else "..")
    notation += "o|" if link["single_child"] else "o{"
    description = ",".join(link["columns"]) + " → " + ",".join(link["parent_columns"])
    return link["parent"], notation, link["child"], description


catalog = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8-sig"))
docs = Path("docs")
for name, overview in (("er", False), ("er_overview", True)):
    columns = {table: [] for table in catalog["relations"]}
    for column in catalog["attributes"]:
        if not overview or column["pk"] or column["fk"]:
            columns[column["relation"]].append(column)
    diagrams = (docs / f"{name}.mmd").read_text(encoding="utf-8")
    blocks = re.findall(r"^    (\w+) \{\n(.*?)^    \}$", diagrams, re.M | re.S)
    mermaid_tables = {table: [parse_attribute(line) for line in attributes.splitlines()] for table, attributes in blocks}
    expected = {table: [attribute_signature(c) for c in attrs] for table, attrs in columns.items()}
    edge_pattern = r'^    (\w+) ([|o][|o](?:--|\.\.)o[|{]) (\w+) : "(.+)"$'
    actual_edges = re.findall(edge_pattern, diagrams, re.M)
    if mermaid_tables != expected or len(blocks) != len(expected) or sorted(actual_edges) != sorted(
        link_signature(link) for link in catalog["links"]
    ):
        sys.exit(f"FAIL: {name}.mmd не соответствует живой схеме")

    svg = ET.parse(docs / f"{name}.svg").getroot()
    svg_tables, svg_edges = {}, []
    for node in svg:
        if "data-table" in node.attrib:
            table = node.attrib["data-table"]
            if table in svg_tables:
                sys.exit(f"FAIL: {name}.svg повторяет таблицу {table}")
            svg_tables[table] = [child.attrib["data-column"] for child in node if "data-column" in child.attrib]
        if "data-fk" in node.attrib:
            svg_edges.append(tuple(node.attrib[f"data-{attr}"] for attr in (
                "fk", "parent", "child", "columns", "parent-columns", "parent-count", "child-count",
            )))
    expected_svg_edges = [
        (link["name"], link["parent"], link["child"], ",".join(link["columns"]),
         ",".join(link["parent_columns"]), "0..1" if link["optional"] else "1",
         "0..1" if link["single_child"] else "0..*")
        for link in catalog["links"]
    ]
    if svg_tables != {table: [c["name"] for c in attrs] for table, attrs in columns.items()} or sorted(
        svg_edges
    ) != sorted(expected_svg_edges):
        sys.exit(f"FAIL: {name}.svg не соответствует живой схеме")

print(f'PASS: ER/Mermaid/SVG, {len(catalog["relations"])} таблиц, '
      f'{len(catalog["attributes"])} столбцов, {len(catalog["links"])} внешних ключей')

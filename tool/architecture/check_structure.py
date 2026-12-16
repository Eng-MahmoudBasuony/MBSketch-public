"""Check source ownership and resolved Dart dependency boundaries.

This is a source-structure gate, alongside the Dart analyzer and behavior tests.
It reads URI directives outside comments and strings, including conditional
alternatives and part libraries. It does not infer runtime dependencies.
"""

import argparse
import json
from pathlib import Path
import re


ROOT = Path(__file__).resolve().parents[2]
FEATURE_LAYERS = {"data", "domain", "presentation"}
LEGACY_ROOTS = {"application", "domain", "engine", "infrastructure", "presentation"}


def skip_comment(source, start):
    if source.startswith("//", start):
        end = source.find("\n", start + 2)
        return len(source) if end < 0 else end
    depth = 1
    cursor = start + 2
    while cursor < len(source) and depth:
        if source.startswith("/*", cursor):
            depth += 1
            cursor += 2
        elif source.startswith("*/", cursor):
            depth -= 1
            cursor += 2
        else:
            cursor += 1
    return cursor


def read_string(source, start, raw=False):
    quote = source[start]
    delimiter = quote * 3 if source.startswith(quote * 3, start) else quote
    cursor = start + len(delimiter)
    begin = cursor
    while cursor < len(source):
        if source.startswith(delimiter, cursor):
            return cursor + len(delimiter), source[begin:cursor]
        if source[cursor] == "\\" and not raw:
            cursor += 2
        else:
            cursor += 1
    return cursor, source[begin:cursor]


def directives(source):
    cursor = 0
    braces = 0
    while cursor < len(source):
        if source.startswith(("//", "/*"), cursor):
            cursor = skip_comment(source, cursor)
            continue
        raw = source[cursor] == "r" and source[cursor + 1:cursor + 2] in ("'", '"')
        if raw or source[cursor] in ("'", '"'):
            cursor, _ = read_string(source, cursor + int(raw), raw=raw)
            continue
        if source[cursor].isalpha() or source[cursor] == "_":
            match = re.match(r"[\w$]+", source[cursor:])
            word = match.group(0)
            cursor += len(word)
            if braces or word not in {"import", "export", "part"}:
                continue
            while cursor < len(source) and source[cursor] != ";":
                if source.startswith(("//", "/*"), cursor):
                    cursor = skip_comment(source, cursor)
                    continue
                raw = source[cursor] == "r" and source[cursor + 1:cursor + 2] in ("'", '"')
                if raw or source[cursor] in ("'", '"'):
                    cursor, uri = read_string(source, cursor + int(raw), raw=raw)
                    yield word, uri
                else:
                    cursor += 1
            continue
        if source[cursor] == "{":
            braces += 1
        elif source[cursor] == "}":
            braces -= 1
        cursor += 1


def feature_layer(path):
    parts = path.parts
    return parts[3] if len(parts) > 3 and parts[:2] == ("lib", "features") else None


def check(root):
    root = root.resolve()
    lib = root / "lib"
    files = sorted(lib.rglob("*.dart"))
    errors = []
    if not files:
        errors.append("No Dart source files found under lib")
    edges = 0
    domain_edges = {}
    for file in files:
        relative = file.relative_to(root)
        layer = feature_layer(relative)
        feature_source = relative.parts[:2] == ("lib", "features")
        if relative.parts[1] in LEGACY_ROOTS or "application" in relative.parts[2:-1]:
            errors.append(f"Legacy source owner: {relative}")
        elif feature_source and (len(relative.parts) < 5 or layer not in FEATURE_LAYERS):
            errors.append(f"Place feature code under data, domain or presentation: {relative}")
        elif feature_source and "infrastructure" in relative.parts:
            errors.append(f"Feature implementation belongs in data: {relative}")
        for kind, uri in directives(file.read_text()):
            if uri.startswith("package:mbsketch/"):
                target = lib / uri[len("package:mbsketch/"):]
            elif ":" not in uri and uri.endswith(".dart"):
                target = file.parent / uri
            else:
                continue
            target = target.resolve()
            if not target.is_relative_to(lib):
                errors.append(f"Source dependency escapes lib: {relative} -> {uri}")
                continue
            dependency = target.relative_to(root)
            edges += 1
            if not target.is_file():
                errors.append(f"Missing {kind} target: {relative} -> {uri}")
            if relative.parts[:2] == ("lib", "core") and dependency.parts[1] in {"features", "app"}:
                errors.append(f"Core depends on a feature: {relative} -> {dependency}")
            target_layer = feature_layer(dependency)
            if layer == target_layer == "domain":
                owner, other = relative.parts[2], dependency.parts[2]
                if owner != other:
                    domain_edges.setdefault((owner, other), (relative, dependency))
            if layer in {"domain", "data"} and dependency.parts[:3] == ("lib", "app", "di"):
                errors.append(f"Dependency wiring belongs outside {layer}: {relative} -> {dependency}")
            if layer == "presentation" and target_layer == "data":
                owner = "Route" if relative.name.endswith("_route.dart") else "Presentation"
                errors.append(f"{owner} directly depends on data: {relative} -> {dependency}")
            if layer in {"domain", "data"} and target_layer == "presentation":
                errors.append(f"Non-UI owner depends on presentation: {relative} -> {dependency}")
            if layer == "domain" and target_layer == "data":
                errors.append(f"Domain depends on implementation: {relative} -> {dependency}")
    # The reverse direction may be in different files, even without a Dart cycle.
    for (owner, other), (source, target) in domain_edges.items():
        reverse = domain_edges.get((other, owner))
        if owner < other and reverse:
            errors.append(
                f"Mutual feature domain dependencies: {source} -> {target} "
                f"and {reverse[0]} -> {reverse[1]}"
            )
    return {"files": len(files), "edges": edges, "errors": errors}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    args = parser.parse_args()
    report = check(args.root)
    print(json.dumps(report, indent=2))
    return int(bool(report["errors"]))


if __name__ == "__main__":
    raise SystemExit(main())

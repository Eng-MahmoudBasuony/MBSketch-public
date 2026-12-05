"""Check authored ARB parity and direct static UI localization boundaries.

This gate complements gen_l10n and the Dart analyzer. It rejects literal text at
common UI sinks and literal bypasses of the generated compatibility adapter; it
does not infer the provenance of arbitrary runtime/user strings.
"""

import argparse
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
UI_PROPERTIES = {
    "tooltip", "labelText", "hintText", "helperText", "errorText",
    "semanticLabel", "semanticsLabel", "prefixText", "suffixText",
}

NAMED_UI_PROPERTIES = {"Tooltip": {"message"}, "TextSpan": {"text"}, "Semantics": {"label", "hint"}}
LITERAL_SINKS = UI_PROPERTIES | {"Text", "SelectableText", "AppText", "AppSelectableText"} | set().union(*NAMED_UI_PROPERTIES.values())

# Feature UI composes these small adapters; their implementations delegate to
# Flutter. Styles/factories such as FilledButton.styleFrom remain available.
SHARED_UI_IMPLEMENTATIONS = {
    "typography/app_text.dart", "typography/app_selectable_text.dart",
    "buttons/app_button.dart", "buttons/app_icon_button.dart",
    "fields/app_text_field.dart", "dialogs/app_dialog.dart",
    "images/app_image.dart", "feedback/app_progress_indicator.dart",
}
NATIVE_UI_CONSTRUCTORS = {
    "Text": {None, "rich"}, "SelectableText": {None},
    "FilledButton": {None, "icon", "tonal", "tonalIcon"},
    "TextButton": {None, "icon"}, "OutlinedButton": {None, "icon"},
    "ElevatedButton": {None, "icon"},
    "IconButton": {None, "outlined", "filled", "filledTonal"},
    "TextField": {None}, "TextFormField": {None},
    "AlertDialog": {None}, "Dialog": {None, "fullscreen"},
    "Image": {"asset", "memory", "network", "file"},
    "RawImage": {None}, "SvgPicture": {"asset", "memory", "network", "string"},
    "CircularProgressIndicator": {None}, "LinearProgressIndicator": {None},
}


def uses_shared_ui(path):
    if not path.startswith("lib/features/") or "/presentation/" not in path:
        return False
    base = "lib/features/design_system/presentation/"
    return not (path.startswith(base) and path[len(base):] in SHARED_UI_IMPLEMENTATIONS)


def _unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"Duplicate JSON key: {key}")
        result[key] = value
    return result


def load_catalog(path):
    value = json.loads(path.read_text(), object_pairs_hook=_unique_object)
    if not isinstance(value, dict):
        raise ValueError("ARB root must be an object")
    return value


def load_exceptions(path):
    entries = json.loads(path.read_text(), object_pairs_hook=_unique_object)
    if not isinstance(entries, list):
        raise ValueError("UI literal exceptions must be an array")
    identities = set()
    for entry in entries:
        if not isinstance(entry, dict) or not all(
            isinstance(entry.get(key), str) and entry[key].strip()
            for key in ("sink", "value", "reason")
        ):
            raise ValueError("Exceptions require an exact sink/value and a review reason")
        if entry["sink"] not in LITERAL_SINKS:
            raise ValueError("Compatibility API bypasses cannot receive literal exceptions")
        if "path" in entry and (
            not isinstance(entry["path"], str)
            or not entry["path"].startswith("lib/")
            or "*" in entry["path"]
            or ".." in Path(entry["path"]).parts
        ):
            raise ValueError("An exception path must be an exact lib source path")
        identity = entry["sink"], entry["value"], entry.get("path")
        if identity in identities:
            raise ValueError("Duplicate UI literal exception")
        identities.add(identity)
    return entries


def placeholders(message):
    """Read ICU argument names, respecting apostrophe-quoted literal braces."""
    names = set()

    def whitespace(cursor):
        while cursor < len(message) and message[cursor].isspace():
            cursor += 1
        return cursor

    def argument(cursor):
        match = re.match(r"\s*([A-Za-z_][A-Za-z0-9_]*)\s*", message[cursor:])
        if not match:
            raise ValueError("Invalid ICU argument")
        names.add(match[1])
        cursor += len(match[0])
        if message[cursor:cursor + 1] == "}":
            return cursor + 1
        match = re.match(r",\s*(plural|select|selectordinal)\s*,", message[cursor:])
        if not match:
            # Number/date/time formatting does not introduce nested arguments.
            end = message.find("}", cursor)
            if end < 0:
                raise ValueError("Unclosed ICU argument")
            return end + 1
        cursor = whitespace(cursor + len(match[0]))
        offset = re.match(r"offset\s*:\s*\d+\s*", message[cursor:])
        if offset:
            cursor += len(offset[0])
        while cursor < len(message) and message[cursor] != "}":
            selector = re.match(r"(?:=\d+|[A-Za-z_][A-Za-z0-9_]*)\s*\{", message[cursor:])
            if not selector:
                raise ValueError("Invalid ICU selection clause")
            cursor = whitespace(text(cursor + len(selector[0]), nested=True))
        if cursor >= len(message):
            raise ValueError("Unclosed ICU selection")
        return cursor + 1

    def text(cursor, nested=False):
        quoted = False
        while cursor < len(message):
            if message[cursor] == "'":
                if message[cursor:cursor + 2] == "''":
                    cursor += 2
                    continue
                quoted = not quoted
            elif message[cursor] == "{" and not quoted:
                cursor = argument(cursor + 1)
                continue
            elif message[cursor] == "}" and not quoted:
                if nested:
                    return cursor + 1
                raise ValueError("Unmatched ICU closing brace")
            cursor += 1
        if quoted:
            raise ValueError("Unclosed ICU apostrophe quote")
        if nested:
            raise ValueError("Unclosed ICU selection clause")
        return cursor

    text(0)
    return names


def catalog_errors(english, arabic):
    errors = []
    en_keys = {key for key in english if not key.startswith("@")}
    ar_keys = {key for key in arabic if not key.startswith("@")}
    if not en_keys:
        errors.append("English ARB has no messages")
    for key in sorted(en_keys - ar_keys):
        errors.append(f"Arabic ARB is missing {key}")
    for key in sorted(ar_keys - en_keys):
        errors.append(f"Arabic ARB has unknown message {key}")
    legacy_keys = set()
    for key in sorted(en_keys | ar_keys):
        arguments = []
        for locale, catalog in (("en", english), ("ar", arabic)):
            message = catalog.get(key)
            if not isinstance(message, str) or not message.strip():
                errors.append(f"{locale}:{key} must have nonempty text")
                arguments.append(None)
                continue
            try:
                actual = placeholders(message)
            except ValueError as error:
                errors.append(f"{locale}:{key}: {error}")
                arguments.append(None)
                continue
            arguments.append(actual)
            metadata = catalog.get("@" + key, {})
            if not isinstance(metadata, dict):
                errors.append(f"{locale}:{key} metadata must be an object")
                continue
            declared = metadata.get("placeholders", {})
            if not isinstance(declared, dict):
                errors.append(f"{locale}:{key} placeholders must be an object")
            elif locale == "en" or "placeholders" in metadata:
                if set(declared) != actual:
                    errors.append(f"{locale}:{key} placeholder declarations differ: {sorted(declared)} != {sorted(actual)}")
        if len(arguments) == 2 and None not in arguments and arguments[0] != arguments[1]:
            errors.append(f"{key} EN/AR placeholder names differ")
        metadata = english.get("@" + key, {})
        if isinstance(metadata, dict) and metadata.get("x-legacyDictionary") is True:
            legacy = metadata.get("x-legacyKey")
            if not isinstance(legacy, str) or not legacy:
                errors.append(f"{key} legacy dictionary entry has no original key")
            elif legacy in legacy_keys:
                errors.append(f"Duplicate original dictionary key: {legacy}")
            else:
                legacy_keys.add(legacy)
    for locale, catalog in (("en", english), ("ar", arabic)):
        for key in catalog:
            if key.startswith("@") and not key.startswith("@@") and key[1:] not in catalog:
                errors.append(f"{locale} has orphan metadata {key}")
    return errors


def _comment_end(source, cursor):
    if source.startswith("//", cursor):
        end = source.find("\n", cursor)
        return len(source) if end < 0 else end
    depth = 1
    cursor += 2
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


def _expression_end(source, cursor):
    depth = 1
    while cursor < len(source):
        raw = source[cursor:cursor + 1] == "r" and source[cursor + 1:cursor + 2] in ("'", '"')
        if source.startswith(("//", "/*"), cursor):
            cursor = _comment_end(source, cursor)
        elif raw or source[cursor] in ("'", '"'):
            cursor, _, _, _ = _string_end(source, cursor + int(raw), raw)
        else:
            if source[cursor] == "{":
                depth += 1
            elif source[cursor] == "}":
                depth -= 1
                if depth == 0:
                    return cursor
            cursor += 1
    return cursor


def _string_end(source, cursor, raw=False):
    quote = source[cursor]
    delimiter = quote * 3 if source.startswith(quote * 3, cursor) else quote
    cursor += len(delimiter)
    begin = cursor
    expressions = []
    while cursor < len(source) and not source.startswith(delimiter, cursor):
        if source[cursor] == "\\" and not raw:
            cursor += 2
        elif source.startswith("${", cursor) and not raw:
            end = _expression_end(source, cursor + 2)
            expressions.append((cursor + 2, end))
            cursor = end + 1
        else:
            cursor += 1
    return cursor + len(delimiter), begin, cursor, expressions


def tokens(source, base_line=1, expression_scope=()):
    """Small Dart lexer for direct literals; comments never count as UI code."""
    cursor = 0
    while cursor < len(source):
        if source[cursor].isspace():
            cursor += 1
            continue
        if source.startswith(("//", "/*"), cursor):
            cursor = _comment_end(source, cursor)
            continue
        start = cursor
        raw = source[cursor:cursor + 1] == "r" and source[cursor + 1:cursor + 2] in ("'", '"')
        if raw or source[cursor] in ("'", '"'):
            cursor, begin, end, expressions = _string_end(source, cursor + int(raw), raw)
            yield "raw-string" if raw else "string", source[begin:end], source.count("\n", 0, start) + base_line, expression_scope
            for expression_start, expression_end in expressions:
                yield from tokens(source[expression_start:expression_end], source.count("\n", 0, expression_start) + base_line, expression_scope + (expression_start,))
        elif source[cursor].isalpha() or source[cursor] in "_$":
            match = re.match(r"[\w$]+", source[cursor:])
            cursor += len(match[0])
            yield "word", match[0], source.count("\n", 0, start) + base_line, expression_scope
        else:
            cursor += 1
            yield "symbol", source[start:cursor], source.count("\n", 0, start) + base_line, expression_scope


def _has_static_words(value, raw=False):
    # A value-only interpolation (user content, dimensions, numeric data) is not
    # an authored UI label. Words outside interpolation still need a resource.
    if not raw:
        remaining = []
        cursor = 0
        while cursor < len(value):
            if value[cursor] == "\\":
                remaining.append(value[cursor:cursor + 2])
                cursor += 2
            elif value.startswith("${", cursor):
                cursor = _expression_end(value, cursor + 2) + 1
            elif value[cursor] == "$":
                match = re.match(r"\$[A-Za-z_]\w*", value[cursor:])
                cursor += len(match[0]) if match else 1
            else:
                remaining.append(value[cursor])
                cursor += 1
        value = "".join(remaining)
        value = re.sub(r"\\u\{([0-9A-Fa-f]+)\}|\\u([0-9A-Fa-f]{4})|\\x([0-9A-Fa-f]{2})", lambda match: chr(int(next(part for part in match.groups() if part is not None), 16)), value)
        value = re.sub(r"\\[nrt]", "", value)
    return any(character.isalpha() for character in value)


def _enclosing_call(values, index):
    depth = 0
    for cursor in range(index - 1, -1, -1):
        value = values[cursor][1]
        if value == ")":
            depth += 1
        elif value == "(":
            if depth:
                depth -= 1
            else:
                return values[cursor - 1][1] if cursor else None
    return None


def source_errors(source, path, exceptions=(), used=None):
    by_expression = {}
    for token in tokens(source):
        by_expression.setdefault(token[3], []).append(token)
    errors = []

    def allowed(sink, value):
        for index, entry in enumerate(exceptions):
            if entry["sink"] == sink and entry["value"] == value and entry.get("path", path) == path:
                if used is not None:
                    used.add(index)
                return True
        return False

    for values in by_expression.values():
        for index, (kind, value, line, _) in enumerate(values):
            previous = values[index - 1][1] if index else None
            following = values[index + 1][1] if index + 1 < len(values) else None
            if kind == "word" and value == "arabicStrings":
                errors.append(f"{path}:{line}: handwritten Arabic map API is forbidden")
            if kind == "word" and value == "LText":
                errors.append(f"{path}:{line}: retired text widget; resolve localization before AppText")
            if kind == "word" and uses_shared_ui(path) and value in NATIVE_UI_CONSTRUCTORS:
                constructor = None
                is_call = following == "("
                if following == "." and index + 3 < len(values):
                    constructor = values[index + 2][1]
                    is_call = values[index + 3][1] == "("
                if is_call and constructor in NATIVE_UI_CONSTRUCTORS[value]:
                    errors.append(f"{path}:{line}: use the shared UI component for {value}")
            if value == "tr" and previous == "." and following == "(":
                errors.append(f"{path}:{line}: use generated typed localization, not .tr")
            if kind == "word" and value == "localizeMessage" and following == "(":
                boundary_sink = value
                stack = []
                argument_previous = "("
                for argument_index in range(index + 2, len(values)):
                    argument_kind, argument_value, _, _ = values[argument_index]
                    if not stack and argument_value in {",", ")"}:
                        break
                    is_case_pattern = [token[1] for token in values[argument_index + 1:argument_index + 3]] == ["=", ">"]
                    if argument_kind in {"string", "raw-string"} and not is_case_pattern and not any(is_index for _, is_index in stack):
                        errors.append(f"{path}:{line}: literal {boundary_sink} bypasses typed resources")
                        break
                    if argument_value in {"(", "[", "{"}:
                        is_index = argument_value == "[" and (argument_previous in {")", "]"} or re.fullmatch(r"[\w$]+", argument_previous) is not None)
                        stack.append((argument_value, is_index))
                    elif argument_value in {")", "]", "}"} and stack:
                        stack.pop()
                    argument_previous = argument_value
            if kind not in {"string", "raw-string"}:
                continue
            if index and values[index - 1][0] in {"string", "raw-string"}:
                continue  # Adjacent Dart string segments form one UI value.
            end = index + 1
            while end < len(values) and values[end][0] in {"string", "raw-string"}:
                value += values[end][1]
                end += 1
            raw = any(token[0] == "raw-string" for token in values[index:end])
            before = [token[1] for token in values[max(0, index - 2):index]]
            text_sink = before[-2] if len(before) == 2 and before[-1] == "(" and before[-2] in {"Text", "SelectableText", "AppText", "AppSelectableText"} else None
            if (text_sink is None and index >= 4
                    and values[index - 4][1] == "AppText"
                    and values[index - 3][1] == "."
                    and values[index - 1][1] == "("):
                text_sink = "AppText"
            if text_sink and _has_static_words(value, raw=raw) and not allowed(text_sink, value):
                errors.append(f"{path}:{line}: static {text_sink} text must use an ARB resource")
            named_property = len(before) == 2 and before[-1] == ":" and before[-2] in NAMED_UI_PROPERTIES.get(_enclosing_call(values, index), set())
            if len(before) == 2 and before[-1] == ":" and (before[-2] in UI_PROPERTIES or named_property) and _has_static_words(value, raw=raw) and not allowed(before[-2], value):
                errors.append(f"{path}:{line}: static {before[-2]} must use an ARB resource")
    return errors


def check(root):
    errors = []
    catalogs = []
    exceptions = []
    used = set()
    exception_path = root / "tool/localization/ui_literal_exceptions.json"
    if exception_path.exists():
        try:
            exceptions = load_exceptions(exception_path)
        except (OSError, ValueError) as error:
            errors.append(f"tool/localization/ui_literal_exceptions.json: {error}")
            exceptions = []
    for locale in ("en", "ar"):
        path = root / f"lib/l10n/arb/app_{locale}.arb"
        try:
            catalogs.append(load_catalog(path))
        except (OSError, ValueError) as error:
            errors.append(f"{path.relative_to(root)}: {error}")
    if len(catalogs) == 2:
        errors.extend(catalog_errors(*catalogs))
    sources = sorted((root / "lib").rglob("*.dart"))
    if not sources:
        errors.append("No Dart source files found under lib")
    for path in sources:
        relative = path.relative_to(root)
        if relative.parts[:3] == ("lib", "l10n", "generated"):
            continue
        errors.extend(source_errors(path.read_text(), relative.as_posix(), exceptions, used))
    for index, entry in enumerate(exceptions):
        if index not in used:
            errors.append(f"Unused UI literal exception: {entry['sink']} {entry['value']!r}")
    return {"sourceFiles": len(sources), "messages": sum(not key.startswith("@") for key in catalogs[0]) if catalogs else 0, "reviewedLiteralExceptions": len(exceptions), "errors": errors}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    args = parser.parse_args()
    report = check(args.root.resolve())
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return int(bool(report["errors"]))


if __name__ == "__main__":
    raise SystemExit(main())

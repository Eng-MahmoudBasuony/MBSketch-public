"""Resolve archived and split editor source layouts for native QA preparers."""
from dataclasses import dataclass
from pathlib import Path
import re


LEGACY_EDITOR = Path('lib/presentation/editor_app.dart')
CURRENT_EDITOR = Path('lib/features/editor/presentation/editor_window/editor_app.dart')
CURRENT_EDITOR_STATE = CURRENT_EDITOR.with_name('editor_window_state.dart')
CURRENT_APPLICATION = Path('lib/app/bootstrap/mbsketch_app.dart')

# Comparative runs may read an archived feature tree from before the split.
_PREVIOUS_FEATURE_IMPORTS = {
    'features/editor/domain/document/editor_cubit.dart': 'features/editor/application/editor_cubit.dart',
    'features/image_elements/domain/image_import.dart': 'features/image_elements/application/image_import.dart',
    'features/startup/presentation/startup/startup_cubit.dart': 'features/startup/application/startup_cubit.dart',
    'features/startup/presentation/startup/startup_intro_cubit.dart': 'features/startup/application/startup_intro_cubit.dart',
    'features/text_editing/domain/use_cases/text_operation.dart': 'features/text_editing/application/use_cases/text_operation.dart',
    'features/timeline_view/domain/sessions/playback_scope_cubit.dart': 'features/timeline_view/application/playback_scope_cubit.dart',
}

_LEGACY_IMPORTS = {
 'features/startup/presentation/startup/startup_intro_cubit.dart': 'application/startup_intro_cubit.dart',
 'features/startup/presentation/startup/startup_cubit.dart': 'application/startup_cubit.dart','core/document/domain/project.dart': 'domain/project.dart',
 'core/document/domain/raster_artwork.dart': 'domain/raster_artwork.dart',
 'core/document/domain/text_format.dart': 'domain/text_format.dart',
 'core/document/domain/text_language_fonts.dart': 'domain/text_language_fonts.dart',
 'core/media/export_service.dart': 'infrastructure/export_service.dart',
 'core/rendering/artwork.dart': 'engine/artwork.dart',
 'core/rendering/export_timeline.dart': 'engine/export_timeline.dart',
 'core/rendering/renderer.dart': 'engine/renderer.dart',
 'core/rendering/timeline.dart': 'engine/timeline.dart',
 'features/appearance/data/appearance_store.dart': 'infrastructure/appearance_store.dart',
 'features/drawing/presentation/drawing_canvas/drawing_surface.dart': 'features/drawing/drawing_surface.dart',
 'features/drawing_order/presentation/order_editor/drawing_order_cubit.dart': 'application/drawing_order_cubit.dart',
 'features/editor/domain/document/editor_cubit.dart': 'application/editor_cubit.dart',
 'features/editor/presentation/editor_window/editor_app.dart': 'presentation/editor_app.dart',
 'features/focus/domain/focus_effect.dart': 'features/focus/focus_effect.dart',
 'features/image_elements/domain/image_import.dart': 'features/image_elements/image_import.dart',
 'features/layers/presentation/layer_panel/widgets/layer_header.dart': 'presentation/layers/layer_header.dart',
 'features/layers/presentation/layer_panel/widgets/layer_timing_fields.dart': 'presentation/layers/layer_timing_fields.dart',
 'features/project_files/data/project_importer.dart': 'infrastructure/project_importer.dart',
 'features/project_files/data/project_store.dart': 'infrastructure/project_store.dart',
 'features/script_studio/data/codex_executable.dart': 'features/script_studio/infrastructure/codex_executable.dart',
 'features/segment_preview/presentation/preview_range/preview_range_dialog.dart': 'features/segment_preview/preview_range_dialog.dart',
 'features/startup/data/startup_artwork_assets.dart': 'infrastructure/startup_artwork_assets.dart',
 'features/startup/data/startup_sound_preferences.dart': 'infrastructure/startup_sound_preferences.dart',
 'features/text_editing/domain/use_cases/text_operation.dart': 'application/text_operation.dart',
 'features/text_editing/presentation/text_editor/text_editor_dialog.dart': 'presentation/text_editor/text_editor_dialog.dart',
 'features/timeline_view/domain/sessions/playback_scope_cubit.dart': 'features/timeline_view/playback_scope_cubit.dart',
 'features/timeline_view/presentation/timeline/timeline_panel.dart': 'features/timeline_view/timeline_panel.dart',
 'features/timeline_view/presentation/timeline/timeline_view_cubit.dart': 'features/timeline_view/timeline_view_cubit.dart',
 'features/timeline_view/presentation/timeline/widgets/timeline_range_controls.dart': 'features/timeline_view/timeline_range_controls.dart',
 'features/timeline_view/presentation/timeline/widgets/timeline_strip.dart': 'presentation/timeline_strip.dart',
 'features/timeline_view/presentation/timeline/workspace_split.dart': 'features/timeline_view/workspace_split.dart'}

_IMPORT = re.compile(
    r"(?m)^(?P<lead>[ \t]*import[ \t]+)(?P<quote>['\"])(?P<uri>[^'\"\n]+)(?P=quote)(?P<suffix>[^;\n]*;)(?P<newline>\n?)",
)
_APPLICATION_DECLARATION = re.compile(
    r'^class (\w+App) extends StatefulWidget\s*\{', re.MULTILINE,
)


def resolve_source_file(root, current_relative, legacy_relative):
    """Resolve one reviewed file pair, including partial observer fixtures."""
    current = Path(current_relative)
    candidates = [current, Path(legacy_relative)]
    previous = _PREVIOUS_FEATURE_IMPORTS.get(current.as_posix().removeprefix('lib/'))
    if previous:
        candidates.append(Path('lib') / previous)
    found = [Path(root) / p for p in candidates if (Path(root) / p).is_file()]
    if len(found) != 1:
        raise ValueError('Unsupported or ambiguous archived source file layout')
    return found[0]


def resolve_artwork_owner(root):
    """Find ArtworkStore in a single library or its declared Dart part."""
    entry = resolve_source_file(root, 'lib/core/rendering/artwork.dart',
                                'lib/engine/artwork.dart')
    part = entry.with_name('artwork_store.dart')
    declared = "part 'artwork_store.dart';" in entry.read_text().splitlines()
    if declared != part.is_file() or (declared and
            "part of 'artwork.dart';" not in part.read_text().splitlines()):
        raise ValueError('Incomplete or ambiguous artwork store layout')
    return part if declared else entry


def resolve_editor_owner(root):
    """Find the lifecycle owner, while keeping the widget import path stable."""
    root = Path(root)
    entry = resolve_source_file(root, CURRENT_EDITOR, LEGACY_EDITOR)
    state = root / CURRENT_EDITOR_STATE
    split = any(m['uri'] == CURRENT_EDITOR_STATE.name for m in _IMPORT.finditer(entry.read_text()))
    if split != state.is_file() or (split and entry == root / LEGACY_EDITOR):
        raise ValueError('Incomplete or ambiguous editor state layout')
    return state if split else entry


def write_editor_observer(path, source, declaration, symbol):
    """Insert an observer in a disposable checkout and expose its QA hook."""
    split = path.name == CURRENT_EDITOR_STATE.name
    marker = ('class EditorWindowState extends ' if split
              else 'class EditorWindow extends StatefulWidget {')
    if source.count(marker) != 1:
        raise ValueError('Expected editor declaration was not found')
    if split:
        # Runners still import the widget library. Expose only the probe on
        # their disposable snapshot, leaving production and templates untouched.
        entry = path.with_name(CURRENT_EDITOR.name)
        original = entry.read_text()
        export = f"export '{path.name}' show {symbol};\n"
        if export in original:
            raise ValueError('Observer already installed')
        entry.write_text(export + original)
    path.write_text(source.replace(marker, declaration + '\n\n' + marker, 1))


@dataclass(frozen=True)
class QaSourceLayout:
    root: Path
    editor_relative: Path
    application_class: str
    legacy: bool

    @property
    def editor(self):
        return self.root / self.editor_relative

    def adapt_legacy_main(self, source):
        """Adapt generated imports/constructors; current generation is unchanged."""
        if not self.legacy:
            if (self.root / 'lib/features/editor/application').is_dir():
                return adapt_dart_template(self.root, source)
            return source
        bootstrap = 'package:mbsketch/app/bootstrap/mbsketch_app.dart'
        if len([m for m in _IMPORT.finditer(source) if m['uri'] in {bootstrap, 'app/bootstrap/mbsketch_app.dart'}]) != 1:
            raise ValueError('Expected one current QA application import')

        return adapt_dart_template(self.root, source)


def detect_source_layout(root):
    root = Path(root)
    editor_path = resolve_editor_owner(root)
    legacy = editor_path == root / LEGACY_EDITOR
    current = not legacy
    bootstrap = (root / CURRENT_APPLICATION).is_file()
    if legacy == current or (legacy and bootstrap) or (current and not bootstrap):
        raise ValueError('Unsupported or ambiguous archived source layout')
    editor = editor_path.relative_to(root)
    application = editor if legacy else CURRENT_APPLICATION
    declarations = _APPLICATION_DECLARATION.findall((root / application).read_text())
    supported = {'OpenDoodlerApp', 'MBSketchApp'} if legacy else {'MBSketchApp'}
    if len(declarations) != 1 or declarations[0] not in supported:
        raise ValueError('Unsupported or ambiguous archived application declaration')
    return QaSourceLayout(root, editor, declarations[0], legacy)



def _legacy_import(relative):
    if relative.startswith('core/document/domain/'):
        return 'domain/' + relative[len('core/document/domain/'):]
    if relative.startswith('core/rendering/'):
        return 'engine/' + relative[len('core/rendering/'):]
    return _LEGACY_IMPORTS.get(relative, relative)


def adapt_dart_template(root, source):
    """Resolve generated local imports and app constructors against a QA checkout.

    Plain observer-test fixtures stay unchanged. Current-layout templates retain
    their exact text; legacy adaptations require real matching source members.
    """
    root = Path(root)
    package = 'package:mbsketch/'
    matches = list(_IMPORT.finditer(source))
    relevant = [m for m in matches if m['uri'].startswith(package) or
                _legacy_import(m['uri']) != m['uri'] or
                m['uri'] == 'app/bootstrap/mbsketch_app.dart']
    if not relevant:
        return source
    replacements = {}
    layouts = set()
    application = None
    bootstrap_import = None
    editor_fully_imported = False
    for match in matches:
        uri = match['uri']
        if uri.startswith(package):
            relative, prefix = uri[len(package):], package
        elif ':' not in uri:
            relative, prefix = uri, ''
        else:
            continue
        current = Path('lib') / relative
        bootstrap = current == CURRENT_APPLICATION
        legacy = LEGACY_EDITOR if bootstrap else Path('lib') / _legacy_import(relative)
        if current == legacy:
            resolved = root / current
            if not resolved.is_file():
                raise ValueError('Archived source lacks QA import: ' + relative)
            if resolved == root / LEGACY_EDITOR and match['suffix'].strip() == ';':
                editor_fully_imported = True
            continue
        resolved = resolve_source_file(root, current, legacy)
        old = resolved == root / legacy
        layouts.add(old)
        if bootstrap:
            declarations = _APPLICATION_DECLARATION.findall(resolved.read_text())
            supported = {'OpenDoodlerApp', 'MBSketchApp'} if old else {'MBSketchApp'}
            if application is not None or len(declarations) != 1 or declarations[0] not in supported:
                raise ValueError('Unsupported or ambiguous QA application declaration')
            application = declarations[0]
            bootstrap_import = (match, old)
        elif old and resolved == root / LEGACY_EDITOR and match['suffix'].strip() == ';':
            editor_fully_imported = True
        if resolved != root / current:
            replacements[match.start()] = (
                match['lead'] + match['quote'] + prefix + resolved.relative_to(root / 'lib').as_posix()
                + match['quote'] + match['suffix'] + match['newline']
            )
    if len(layouts) > 1:
        raise ValueError('Mixed current and legacy QA source imports')
    if not replacements:
        return source
    if bootstrap_import is not None and bootstrap_import[1]:
        match = bootstrap_import[0]
        if editor_fully_imported and match['suffix'].strip() == ';':
            replacements[match.start()] = ''
        else:
            # Keep its namespace/filter when another import does not expose the
            # application. Only the renamed class in show/hide lists changes.
            replacement = replacements[match.start()]
            replacements[match.start()] = re.sub(
                r'\b(show|hide)([^;]*);',
                lambda clause: clause[1] + re.sub(
                    r'\bMBSketchApp\b', application, clause[2],
                ) + ';',
                replacement,
            )
    updated = _IMPORT.sub(lambda match: replacements.get(match.start(), match[0]), source)
    if application is not None:
        updated = re.sub(
            r'\b(?P<qualifier>\w+\.)?MBSketchApp(?=\s*\()',
            lambda constructor: (constructor['qualifier'] or '') + application,
            updated,
        )
    return updated


def write_qa_template(template, destination, checkout):
    """Write checkout-compatible Dart, retaining original bytes for current QA."""
    data = Path(template).read_bytes()
    source = data.decode('utf-8')
    adapted = adapt_dart_template(checkout, source)
    Path(destination).write_bytes(data if adapted == source else adapted.encode('utf-8'))

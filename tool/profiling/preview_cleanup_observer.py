"""Observe existing dispose Futures only in a separate, disposable QA checkout."""
from pathlib import Path

from qa_source_layout import resolve_source_file

ROOT = Path(__file__).resolve().parents[2]


def install(checkout):
    checkout = Path(checkout).resolve()
    if checkout == ROOT or ROOT in checkout.parents:
        raise ValueError('Cleanup observation requires a separate QA checkout')
    path = resolve_source_file(checkout, 'lib/features/editor/presentation/editor_window/editor_app.dart', 'lib/presentation/editor_app.dart')
    source = path.read_text()
    anchor = '  void dispose() {'
    selection = '    selectionDrag.reset();'
    candidates = []
    offset = 0
    while True:
        start = source.find(anchor, offset)
        if start < 0:
            break
        end = source.find('\n    super.dispose();', start)
        next_dispose = source.find(anchor, start + len(anchor))
        if end >= 0 and (next_dispose < 0 or end < next_dispose) and selection in source[start:end]:
            candidates.append((start, end))
        offset = start + len(anchor)
    if len(candidates) != 1:
        raise ValueError('Expected editor disposal boundary was not found')
    start, end = candidates[0]
    block = source[start:end]
    if 'previewAuditCleanup' in block:
        raise ValueError('Observer already installed')
    block = block.replace(anchor, '''  void dispose() {
    void observe(String name, Future<dynamic>? pending) {
      if (pending != null) {
        final sink = previewAuditCleanup;
        if (sink is Map<String, Future<dynamic>>) sink[name] = pending;
      }
    }''', 1)
    calls = {
        'saveSubscription?.cancel();': "observe('saveSubscription', saveSubscription?.cancel());",
        'projectSave.close();': "observe('projectSave', projectSave.close());",
        'recentProjects.close();': "observe('recentProjects', recentProjects.close());",
        'librarySubscription?.cancel();': "observe('librarySubscription', librarySubscription?.cancel());",
        'libraryCubit.close();': "observe('libraryCubit', libraryCubit.close());",
        'snapshots.close();': "observe('snapshots', snapshots.close());",
        'subscription?.cancel();': "observe('subscription', subscription?.cancel());",
        'scopeSubscription?.cancel();': "observe('scopeSubscription', scopeSubscription?.cancel());",
        'playbackScope.close();': "observe('playbackScope', playbackScope.close());",
        'audio.dispose();': "observe('audio', audio.dispose());",
        'unawaited(startupAudio.dispose());': "observe('startupAudio', startupAudio.dispose());",
        'drawing.close();': "observe('drawing', drawing.close());",
        'editor.close();': "observe('editor', editor.close());",
        'art.dispose();': "observe('art', art.dispose());",
    }
    # Match full lines, preserving call order and invoking each call exactly once.
    lines = block.splitlines()
    for old, new in calls.items():
        matches = [i for i, line in enumerate(lines) if line.strip() == old]
        if len(matches) != 1:
            raise ValueError(f'Expected one disposal call: {old}')
        line = lines[matches[0]]
        lines[matches[0]] = line[:len(line) - len(line.lstrip())] + new
    updated = source[:start] + '\n'.join(lines) + source[end:]
    declaration = 'class EditorWindow extends StatefulWidget {'
    if updated.count(declaration) != 1:
        raise ValueError('Expected editor declaration was not found')
    updated = updated.replace(declaration, 'Map<String, Future<dynamic>>? previewAuditCleanup;\n\n' + declaration, 1)
    path.write_text(updated)

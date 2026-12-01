"""Select affected Flutter tests; unknown runtime inputs retain the full gate."""

import argparse
from collections import defaultdict, deque
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from tool.architecture.check_structure import directives
from tool.regression.check import load_contracts

VISUALS = [
    'test/startup_view_test.dart',
    'test/layers/layers_workspace_test.dart',
    'test/project_settings/project_settings_dialog_test.dart',
    'test/svg_import_widget_test.dart',
    'test/text_operation_widget_test.dart',
]
EXPORTS = [
    'test/export_probe_test.dart',
    'test/focus_export_test.dart',
    'test/platform_export_native_test.dart',
]
GLOBAL_INPUTS = {
    'pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml', 'l10n.yaml',
    'dart_test.yaml', 'build.yaml', 'test/dart_test.yaml',
}
RUNTIME_ROOTS = {
    'assets', 'android', 'ios', 'linux', 'macos', 'windows', 'web',
    'third_party', 'packages', 'plugins', 'native', 'integration_test',
}


def git(root, *args):
    return subprocess.check_output(['git', *args], cwd=root, stderr=subprocess.PIPE)


def dependency_graph(root, old_sources):
    """Union current directives with changed/deleted base directives.

    Keep unresolved local targets as graph nodes: generated parts/localizations
    need not exist before pub get. Both conditional alternatives are included.
    """
    reverse = defaultdict(set)
    sources = {}
    for folder in ('lib', 'test'):
        for path in (root / folder).rglob('*.dart'):
            if not path.resolve().is_relative_to(root.resolve()):
                raise ValueError(f'External Dart source: {path.relative_to(root)}')
            sources[path.relative_to(root).as_posix()] = path.read_text()
    for name, source in [*sources.items(), *old_sources.items()]:
        for _, uri in directives(source):
            if uri.startswith('file:'):
                raise ValueError(f'Unsupported dependency URI: {name}')
            if uri.startswith('package:mbsketch/'):
                target = root / 'lib' / uri.removeprefix('package:mbsketch/')
            elif ':' not in uri and uri.endswith('.dart'):
                target = root / Path(name).parent / uri
            else:
                continue
            if any(char in uri for char in ('\\', '$', '%')):
                raise ValueError(f'Unsupported dependency URI: {name}')
            target = target.resolve()
            if not target.is_relative_to(root.resolve()):
                raise ValueError(f'Local dependency escapes repository: {name} -> {uri}')
            reverse[target.relative_to(root.resolve()).as_posix()].add(str(name))
    return reverse


def plan_affected(root, changed, old_sources=None, contracts=()):
    tests = {p.relative_to(root).as_posix() for p in (root / 'test').rglob('*_test.dart')}
    fixture_tests = defaultdict(set)
    for contract in contracts:
        for fixture in contract['fixtures']:
            fixture_tests[fixture].update(contract['tests'])
    seeds, selected, reasons = set(), set(), []
    for name in changed:
        path = Path(name)
        if path.is_absolute() or '..' in path.parts or not path.parts:
            raise ValueError(f'Unsafe changed path: {name}')
        top = path.parts[0]
        if name in GLOBAL_INPUTS or path.name == 'flutter_test_config.dart' or top in RUNTIME_ROOTS:
            return result('full', [], [f'Shared runtime/build input: {name}'])
        if top in {'lib', 'test'} and path.suffix == '.dart':
            seeds.add(name)
        elif name in fixture_tests:
            selected.update(fixture_tests[name])
            reasons.append(f'Registered fixture: {name}')
        elif top in {'lib', 'test'}:
            return result('full', [], [f'Unmapped runtime/test input: {name}'])
        elif top in {'docs', '.github'} or (len(path.parts) == 1 and path.suffix == '.md'):
            continue
        elif name.startswith(('tool/ci/', 'tool/architecture/', 'tool/regression/')):
            continue
        elif name == 'tool/sync_releases.py':
            continue
        else:
            return result('full', [], [f'Unmapped input: {name}'])
    reverse = dependency_graph(root, old_sources or {})
    for seed in seeds:
        visited, pending = set(), deque([seed])
        while pending:
            node = pending.popleft()
            if node in visited:
                continue
            visited.add(node)
            pending.extend(reverse[node] - visited)
        affected = visited & tests
        if not affected:
            return result('full', [], [f'No test coverage could be resolved: {seed}'])
        selected.update(affected)
    if seeds:
        reasons.append('Changed tests and transitive local import/export/part consumers')
    if not selected:
        return result('none', [], ['No Flutter runtime/test inputs changed'])
    if selected == tests:
        return result('full', [], ['Every test is affected'])
    return result('affected', sorted(selected), reasons)


def result(mode, tests, reasons):
    return {'schemaVersion': 1, 'mode': mode, 'tests': tests, 'reasons': reasons,
            'runFlutter': mode != 'none', 'buildMacos': mode == 'full'}


def make_plan(root, suite, base):
    head = git(root, 'rev-parse', 'HEAD').decode().strip()
    changed = []
    if suite == 'full':
        plan = result('full', [], ['Explicit complete pre-release/manual gate'])
    elif suite != 'affected':
        selected = {'visuals': VISUALS, 'exports': EXPORTS,
                    'hosted-failures': VISUALS + EXPORTS + ['test/video_director_automatic_test.dart']}[suite]
        plan = result('affected', selected, [f'Explicit diagnostic: {suite}'])
    else:
        try:
            if not base:
                raise ValueError('Missing PR base commit')
            base = git(root, 'rev-parse', '--verify', '--end-of-options', f'{base}^{{commit}}').decode().strip()
            # Compare the immutable PR base with its tested merge tree. Disable
            # rename detection so both old and new paths remain impact inputs.
            changed = [p for p in git(root, 'diff', '--no-renames', '--name-only', '-z', base, head, '--').decode().split('\0') if p]
            old = {}
            for name in changed:
                if name.endswith('.dart') and name.startswith(('lib/', 'test/')):
                    try:
                        old[name] = git(root, 'show', f'{base}:{name}').decode()
                    except subprocess.CalledProcessError:
                        pass  # Added files have no base directives.
            contracts = load_contracts(root, root / 'tool/regression/contracts.json')
            plan = plan_affected(root, changed, old, contracts)
        except (subprocess.CalledProcessError, ValueError, OSError, UnicodeError) as error:
            plan = result('full', [], [f'Impact cannot be qualified: {type(error).__name__}'])
    return {**plan, 'requestedSuite': suite, 'head': head, 'base': base, 'changedFiles': changed}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--base', help='Immutable pull_request.base.sha; missing history falls back to full')
    parser.add_argument('--suite', choices=['affected', 'full', 'visuals', 'exports', 'hosted-failures'], default='affected')
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--github-output', type=Path)
    args = parser.parse_args()
    plan = make_plan(args.root.resolve(), args.suite, args.base)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(plan, indent=2) + '\n')
    if args.github_output:
        with args.github_output.open('a') as output:
            output.write('plan=' + json.dumps(plan, separators=(',', ':')) + '\n')
            output.write(f"run-flutter={str(plan['runFlutter']).lower()}\n")
            output.write(f"build-macos={str(plan['buildMacos']).lower()}\n")
    print(json.dumps(plan, indent=2))


if __name__ == '__main__':
    main()

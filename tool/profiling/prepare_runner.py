"""Prepare an ignored, independently identified native Profile runner."""
import pathlib
import subprocess
import plistlib
import shutil

root = pathlib.Path(__file__).resolve().parents[2]
runner = root / 'artifacts/profiling/runner'
if not runner.exists():
    subprocess.run(['flutter', 'create', '--platforms=macos', '--project-name=mbsketch_profile', '--org=com.mbsketch.profiling', str(runner)], check=True)
# App assets use existing rootBundle paths; no production file is copied/changed.
assets = runner / 'assets'
if not assets.exists():
    assets.symlink_to(root / 'assets', target_is_directory=True)
source = (root / 'pubspec.yaml').read_text()
flutter_start = source.index('\nflutter:\n')
overrides_start = source.find('\ndependency_overrides:')
flutter_section = source[flutter_start:overrides_start if overrides_start >= 0 else None]
overrides = source[source.index('\ndependency_overrides:'):] if '\ndependency_overrides:' in source else ''
# Override paths are resolved from the isolated runner.
overrides = overrides.replace('path: third_party/', f'path: {root}/third_party/')
(runner / 'pubspec.yaml').write_text(f'''name: mbsketch_profile
publish_to: none
environment:
  sdk: ^3.13.2
dependencies:
  flutter:
    sdk: flutter
  flutter_bloc: ^9.1.1
  mbsketch:
    path: {root}
dev_dependencies:
  flutter_test:
    sdk: flutter
  integration_test:
    sdk: flutter
  shared_preferences_platform_interface: ^2.4.2
''' + overrides + flutter_section)
for destination, template in [('integration_test/editor_performance_test.dart', 'editor_performance.dart.template'), ('test_driver/driver.dart', 'driver.dart.template')]:
    target = runner / destination
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text((root / 'tool/profiling' / template).read_text())
window = runner / 'macos/Runner/MainFlutterWindow.swift'
text = window.read_text()
if 'setContentSize(NSSize(width: 1360' not in text:
    text = text.replace('super.awakeFromNib()', 'setContentSize(NSSize(width: 1360, height: 900))\n    super.awakeFromNib()')
    window.write_text(text)
entitlements = runner / 'macos/Runner/DebugProfile.entitlements'
settings = plistlib.loads(entitlements.read_bytes())
settings['com.apple.security.network.client'] = True
entitlements.write_bytes(plistlib.dumps(settings))
shutil.copyfile(root / 'pubspec.lock', runner / 'pubspec.lock')
subprocess.run(['flutter', 'pub', 'get'], cwd=runner, check=True)
print(runner)

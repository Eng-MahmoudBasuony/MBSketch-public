import importlib.util
from pathlib import Path
import tempfile
import unittest


spec = importlib.util.spec_from_file_location("check_structure", Path(__file__).with_name("check_structure.py"))
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)


class StructureTests(unittest.TestCase):
    def test_ignores_comments_and_code_examples(self):
        source = '''// import 'fake.dart';
/* outer /* nested */ export 'fake.dart'; */
import 'real.dart';
const example = """import 'example.dart';""";
class View { final text = "export 'another.dart';"; }
'''
        self.assertEqual(list(checker.directives(source)), [("import", "real.dart")])

    def test_conditional_exports_and_part_libraries(self):
        source = "export 'stub.dart' if (dart.library.io) 'native.dart'; part of 'owner.dart';"
        self.assertEqual(list(checker.directives(source)), [
            ("export", "stub.dart"), ("export", "native.dart"), ("part", "owner.dart")])

    def run_tree(self, files):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name, content in files.items():
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(content)
            return checker.check(root)

    def test_real_owner_directions_pass(self):
        report = self.run_tree({
            "lib/app/bootstrap/app.dart": "import '../../features/editor/presentation/page.dart';",
            "lib/features/editor/presentation/page.dart": "import '../application/editor.dart';",
            "lib/features/editor/application/editor.dart": "import '../../../core/document/project.dart';",
            "lib/core/document/project.dart": "class Project {}",
        })
        self.assertEqual(report["errors"], [])

    def test_rejects_reverse_owners_and_legacy_paths(self):
        report = self.run_tree({
            "lib/core/renderer.dart": "import '../features/editor/presentation/page.dart';",
            "lib/features/editor/application/editor.dart": "import '../presentation/page.dart';",
            "lib/features/editor/domain/rules.dart": "import '../data/store.dart';",
            "lib/features/editor/data/store.dart": "class Store {}",
            "lib/features/editor/presentation/page.dart": "class Page {}",
            "lib/presentation/legacy.dart": "class Legacy {}",
        })
        self.assertEqual(len(report["errors"]), 4)

    def test_rejects_missing_conditional_target(self):
        report = self.run_tree({
            "lib/core/codec.dart": "export 'stub.dart' if (dart.library.io) 'missing.dart';",
            "lib/core/stub.dart": "class Stub {}",
        })
        self.assertEqual(len(report["errors"]), 1)
        self.assertIn("missing.dart", report["errors"][0])

    def test_rejects_an_empty_or_wrong_project_root(self):
        report = self.run_tree({})
        self.assertEqual(report["errors"], ["No Dart source files found under lib"])


if __name__ == "__main__":
    unittest.main()

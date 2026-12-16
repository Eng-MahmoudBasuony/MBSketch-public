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
            "lib/features/editor/presentation/page.dart": "import '../domain/use_cases/editor.dart';",
            "lib/features/editor/domain/use_cases/editor.dart": "import '../../../../core/document/project.dart';",
            "lib/core/document/project.dart": "class Project {}",
        })
        self.assertEqual(report["errors"], [])

    def test_rejects_reverse_owners_and_legacy_paths(self):
        report = self.run_tree({
            "lib/core/renderer.dart": "import '../features/editor/presentation/page.dart';",
            "lib/features/editor/domain/editor.dart": "import '../presentation/page.dart';",
            "lib/features/editor/domain/rules.dart": "import '../data/store.dart';",
            "lib/features/editor/data/store.dart": "class Store {}",
            "lib/features/editor/presentation/page.dart": "class Page {}",
            "lib/presentation/legacy.dart": "class Legacy {}",
        })
        self.assertEqual(len(report["errors"]), 4)

    def test_rejects_mutual_domain_dependencies_across_distinct_files(self):
        files = {
            "lib/features/editor/domain/session.dart":
                "import 'package:mbsketch/features/audio/domain/model.dart';",
            "lib/features/audio/domain/model.dart": "class Audio {}",
            "lib/features/editor/domain/result.dart": "class Result {}",
        }
        self.assertEqual(self.run_tree(files)["errors"], [])
        files["lib/features/audio/domain/adapter.dart"] = (
            "import '../../editor/domain/result.dart';"
        )
        errors = self.run_tree(files)["errors"]
        self.assertEqual(len(errors), 1)
        self.assertIn("Mutual feature domain dependencies", errors[0])
        self.assertIn("adapter.dart", errors[0])
        self.assertIn("session.dart", errors[0])

    def test_rejects_retired_layer_in_features_and_shared_media(self):
        for owner in ("lib/features/editor", "lib/core/media"):
            with self.subTest(owner=owner):
                report = self.run_tree({f"{owner}/application/session.dart": "class Session {}"})
                self.assertEqual(len(report["errors"]), 1)
                self.assertIn("Legacy source owner", report["errors"][0])

    def test_sessions_cannot_import_a_concrete_adapter_from_another_feature(self):
        report = self.run_tree({
            "lib/features/editor/domain/sessions/edit.dart":
                "import 'package:mbsketch/features/media/data/codec.dart';",
            "lib/features/media/data/codec.dart": "class Codec {}",
        })
        self.assertEqual(len(report["errors"]), 1)
        self.assertIn("Domain depends on implementation", report["errors"][0])

    def test_features_only_contain_recognized_layers(self):
        for path in ("foo_feature.dart", "helpers/foo.dart", "assets/logo.dart"):
            with self.subTest(path=path):
                report = self.run_tree({f"lib/features/foo/{path}": "class Foo {}"})
                self.assertEqual(len(report["errors"]), 1)
                self.assertIn("Place feature code", report["errors"][0])

    def test_routes_get_dependencies_from_composition(self):
        files = {
            "lib/app/di/foo_dependencies.dart": "import '../../features/foo/data/store.dart';",
            "lib/features/foo/data/store.dart": "class Store {}",
            "lib/features/foo/presentation/view/foo_route.dart":
                "import '../../../../app/di/foo_dependencies.dart';",
        }
        self.assertEqual(self.run_tree(files)["errors"], [])
        files["lib/features/foo/presentation/view/foo_route.dart"] = "import '../../data/store.dart';"
        self.assertIn("Route directly depends", self.run_tree(files)["errors"][0])

    def test_widgets_cannot_import_data_across_features(self):
        report = self.run_tree({
            "lib/features/foo/data/store.dart": "class Store {}",
            "lib/features/bar/presentation/view/widgets/card.dart":
                "import '../../../../foo/data/store.dart';",
        })
        self.assertIn("Presentation directly depends", report["errors"][0])

    def test_wiring_cannot_be_imported_by_domain_or_data(self):
        report = self.run_tree({
            "lib/app/di/foo_dependencies.dart": "class Factory {}",
            "lib/features/foo/data/store.dart": "import '../../../app/di/foo_dependencies.dart';",
            "lib/features/foo/domain/rule.dart": "import '../../../app/di/foo_dependencies.dart';",
        })
        self.assertEqual(len(report["errors"]), 2)
        self.assertTrue(all("Dependency wiring" in error for error in report["errors"]))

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

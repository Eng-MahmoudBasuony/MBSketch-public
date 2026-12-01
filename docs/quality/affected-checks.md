# Affected checks on pull requests

Pull requests use `tool/ci/plan_quality.py` instead of automatically running the
complete sequential Flutter suite and macOS Release build. The Ubuntu `plan`
job always checks release metadata, regression-catalog integrity and the Python
tests for impact selection and Dart dependency parsing. The separate permanent
regression workflow retains its existing checks.

For Flutter changes, macOS still runs `flutter analyze` and the selected tests
with the existing native-export define, sequential policy, assertions and JSON
reporter. Only a complete gate builds macOS Release. Documentation and quality
tool changes avoid the Flutter job unless a registered fixture links them to
Flutter regression coverage. No application code, version or test assertions
are changed by this policy.

## How selection works

- Compare the immutable pull-request base SHA with the tested merge checkout,
  covering every commit in the PR. Checkout fetches both merge parents. Missing
  history selects the complete gate, rather than guessing from the last commit.
- Resolve local relative and `package:mbsketch/` imports, exports, conditional
  alternatives and parts. Walk reverse dependencies to existing `test/**/*_test.dart`
  files, including shared test helpers and indirect consumers.
- Include old directives from modified/deleted files. Rename detection is
  disabled in the change list so both old and new paths are considered.
- Select each changed test itself. Registered fixture changes select that
  contract's tests. An empty selection starts no Flutter test process; it cannot
  accidentally invoke `flutter test` without paths.
- Preserve the selected paths and reasons in the `quality-plan-*` artifact.
  The runner rejects a plan from another checkout, missing/unsafe test paths or
  an ambiguous empty affected selection. Child test failures remain failures.

The shared directive reader is a static dependency parser, not a runtime call
graph. Asset loading, native tools, reflection and code generation cannot always
be inferred from Dart imports. Dependency/SDK configuration, platform/native/web
files, assets, unmapped fixtures, unsupported URI forms and uncovered source
changes therefore retain the complete suite and Release build. If all tests
are affected, selection also becomes an explicit complete gate. A change to a
widely shared file may legitimately select many tests.

## Complete validation before releases

Manual dispatch of **Public source quality** still defaults to `full`; the
existing `visuals`, `exports` and `hosted-failures` diagnostics remain available.
The release preparation script still requires its complete suite, native audio
checks and Release build. Impact selection does not change release acceptance,
opt-in native/manual checks, listening or physical performance requirements.

Local examples:

```sh
python3 -m unittest discover -s tool/ci -p 'test_*.py'
python3 tool/ci/plan_quality.py --base origin/develop \
  --output artifacts/hosted-quality/test-plan.json
python3 tool/ci/run_tests.py --plan artifacts/hosted-quality/test-plan.json
python3 tool/ci/plan_quality.py --suite full \
  --output artifacts/hosted-quality/full-plan.json
```

The planner compares committed trees; commit the intended changes before using
the local example. The full-plan command creates a plan; execution requires the
runner command explicitly.

The base/merge behavior follows the [GitHub pull-request event contract](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request)
and [checkout's shallow-history inputs](https://github.com/actions/checkout/tree/v7.0.1).

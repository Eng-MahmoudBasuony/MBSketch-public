// Editable README example rendered through MBSketch.
import 'package:mbsketch/features/library/application/default_demo_project.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/local_trace_svg.dart';

const _navy = 0xff102443;
const _teal = 0xff087f84;

Future<DoodleProject> createPubGetDemo() async {
  final demo = await createDefaultDemoProject();
  return DoodleProject(
    title: 'What flutter pub get does',
    settings: demo.settings,
    scenes: [
      Scene(
        name: 'From constraints to locked versions',
        holdDuration: 1.65,
        cameras: [
          CameraMove(
            start: 0,
            end: .85,
            fromX: 320,
            fromY: 127,
            fromZoom: 1.12,
            toZoom: 1,
            ease: CameraEase.easeInOut,
          ),
          CameraMove(
            start: 7.4,
            end: 8.2,
            fromZoom: 1.035,
            toZoom: 1,
            ease: CameraEase.easeInOut,
          ),
        ],
        graphics: [
          _text('What happens when you run', 62, 54, 750, 26, .55),
          _svg(
            'Terminal prompt',
            63,
            104,
            68,
            46,
            .34,
            '0 0 68 46',
            '<rect x="2" y="2" width="64" height="42" rx="8" fill="#d9eff1"/>'
                '<path d="m17 14 11 9-11 9m19 0h15" fill="none" stroke="#102443" stroke-width="3"/>',
          ),
          _text(
            'flutter pub get',
            151,
            100,
            700,
            39,
            .65,
            bold: true,
            color: _teal,
          ),
          _svg(
            'Manifest illustration',
            72,
            180,
            222,
            170,
            1.05,
            '0 0 222 170',
            _manifest,
          ),
          _text('pubspec.yaml', 76, 363, 235, 24, .46, bold: true),
          _text('Declares constraints', 76, 404, 236, 16, .32),
          _arrow('Read constraints', 301),
          _svg(
            'Solver illustration',
            369,
            178,
            222,
            172,
            1.05,
            '0 0 222 172',
            _solver,
          ),
          _text('Version solver', 372, 363, 235, 24, .46, bold: true),
          _text('Finds compatible versions', 372, 404, 245, 16, .32),
          _arrow('Lock versions', 600),
          _svg(
            'Lockfile illustration',
            665,
            180,
            222,
            170,
            1.05,
            '0 0 222 170',
            _lockfile,
          ),
          _text('pubspec.lock', 670, 363, 235, 24, .46, bold: true),
          _text('Records resolved versions', 670, 404, 245, 16, .32),
          _text(
            'Missing packages go into the local cache.',
            76,
            474,
            810,
            21,
            .72,
            color: _teal,
          ),
        ],
      ),
    ],
  );
}

Graphic _text(
  String text,
  double x,
  double y,
  double width,
  double size,
  double duration, {
  bool bold = false,
  int color = _navy,
}) => Graphic(
  name: text,
  text: text,
  x: x,
  y: y,
  width: width,
  height: size * 1.3,
  fontSize: size,
  duration: duration,
  bold: bold,
  color: color,
);

Graphic _svg(
  String name,
  double x,
  double y,
  double width,
  double height,
  double duration,
  String viewBox,
  String artwork,
) => Graphic(
  name: name,
  x: x,
  y: y,
  width: width,
  height: height,
  duration: duration,
  svg:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$viewBox" '
      'data-mbsketch-reveal="$contourPaintReveal">$artwork</svg>',
);

Graphic _arrow(String name, double x) => _svg(
  name,
  x,
  256,
  50,
  31,
  .25,
  '0 0 50 31',
  '<path d="M3 19h25v9l18-13L28 3v9H3z" fill="#087f84"/>'
      '<path d="M3 19h25v4H3z" fill="#075a63"/>',
);

const _manifest = '''
<path d="M22 128 106 86 207 123 122 164Z" fill="#dce5ed"/>
<g stroke="#102443" stroke-width="2.5" stroke-linejoin="round">
<path d="M31 111 112 70 196 102 115 145 31 122Z" fill="#839db9"/>
<path d="m31 111 84 33 81-42v10l-81 43-84-33Z" fill="#afc3d7"/>
<path d="M32 100 110 60 196 92 115 134Z" fill="#dbebf9"/>
<path d="M45 42 116 7 180 31 180 87 106 125 45 102Z" fill="#bdd9f2"/>
<path d="M45 42 106 64 106 125 45 102Z" fill="#eef6ff"/>
<path d="M106 64 180 31 180 87 106 125Z" fill="#87b7e5"/>
<path d="M45 42 116 7 180 31 106 64Z" fill="#d7eafb"/>
<path d="m75 41 43-21 37 14-44 21Z" fill="#fff"/>
<path d="m119 76 49-23m-49 35 38-18m-38 30 49-23" fill="none" stroke="#547ab1"/>
<path d="m59 62 12 11-12 4m19 10 17 7" fill="none" stroke="#087f84"/>
</g>
<circle cx="195" cy="32" r="4" fill="#e6ad42"/>
<path d="M202 45v13m-6-7h12" stroke="#e6ad42" stroke-width="2.5"/>
''';

const _solver = '''
<path d="M14 127 102 88 210 122 120 166Z" fill="#dce8e5"/>
<g stroke="#102443" stroke-width="2.5" stroke-linejoin="round">
<path d="M23 110 111 68 201 101 115 146 23 121Z" fill="#338e91"/>
<path d="m23 110 92 35 86-44v12l-86 44-92-36Z" fill="#3b9b9d"/>
<path d="M23 110 111 68 201 101 115 146Z" fill="#a6dfd6"/>
<path d="M52 80 100 56 148 73 148 108 101 132 52 113Z" fill="#91c2d8"/>
<path d="M52 80 101 98 101 132 52 113Z" fill="#e0f1fa"/>
<path d="M101 98 148 73 148 108 101 132Z" fill="#70a8c8"/>
<path d="M52 80 100 56 148 73 101 98Z" fill="#bae1ec"/>
<path d="M82 33 126 12 166 27 166 67 121 90 82 75Z" fill="#f0bd58"/>
<path d="M82 33 121 48 121 90 82 75Z" fill="#ffe3a2"/>
<path d="M121 48 166 27 166 67 121 90Z" fill="#d89a37"/>
<path d="M82 33 126 12 166 27 121 48Z" fill="#ffedbf"/>
<path d="m130 59 7 5 15-17M62 95l23 9m24 7 25-13" fill="none" stroke="#087f84" stroke-width="3.5"/>
<path d="m33 70 17-9m114 26 19-9m-6-8 6 8-8 6" fill="none" stroke="#087f84"/>
</g>
<circle cx="64" cy="32" r="4" fill="#e6ad42"/>
<path d="M187 24v14m-7-7h14" stroke="#087f84" stroke-width="2.5"/>
''';

const _lockfile = '''
<path d="M23 130 113 88 210 123 122 164Z" fill="#ebe3d1"/>
<g stroke="#102443" stroke-width="2.5" stroke-linejoin="round">
<path d="M28 108 108 69 195 100 114 143 28 122Z" fill="#c4a975"/>
<path d="m28 108 86 34 81-42v13l-81 43-86-34Z" fill="#dfc48c"/>
<path d="M28 108 108 69 195 100 114 143Z" fill="#f6e5bb"/>
<path d="M48 46 119 11 183 35 183 91 109 129 48 105Z" fill="#f2cf81"/>
<path d="M48 46 109 68 109 129 48 105Z" fill="#fff3d5"/>
<path d="M109 68 183 35 183 91 109 129Z" fill="#e7b857"/>
<path d="M48 46 119 11 183 35 109 68Z" fill="#ffebbd"/>
<path d="m60 66 36 14m-36-3 31 12m-31 0 36 13" stroke="#a8782a"/>
<path d="m81 43 37-18 32 12-37 18Z" fill="#fff9e9"/>
<path d="M124 82v-9c0-10 6-18 14-22 9-5 16-2 16 9v8" fill="none" stroke-width="4"/>
<path d="m117 83 35-17 11 5v23l-35 18-11-6Z" fill="#57baba"/>
<path d="m128 89 35-18v23l-35 18Z" fill="#278a8d"/>
<path d="m142 91 4-2v8l-4 2Z" fill="#102443"/>
</g>
<path d="M194 49v12m-6-6h12" stroke="#e6ad42" stroke-width="2.5"/>
''';

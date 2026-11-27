import 'studio_document.dart';
import 'studio_detailed_art.dart';

/// Original, reusable vector subjects. No lettering, logos or external assets.
final studioStarterArt =
    <StudioAsset>[
          _asset(
            'project-window',
            'Software project',
            'مشروع برمجي',
            'technology',
            ['project', 'code', 'application', 'مشروع', 'كود'],
            'A project window with a toolbar, folders and nested code strokes.',
            [
              _p(
                'M12 18 Q12 12 19 12 H82 Q89 12 89 19 V82 Q89 89 82 89 H19 Q12 89 12 82 Z',
                '#DCECF6',
              ),
              _p('M12 29 H89'),
              _p('M21 21 h1', '#C43C3C'),
              _p('M29 21 h1', '#D9A441'),
              _p('M37 21 h1', '#367C48'),
              _p('M22 41 H31 L35 45 H46 V55 H22 Z', '#B9CEDB'),
              _p('M22 64 H31 L35 68 H46 V78 H22 Z', '#B9CEDB'),
              _p(
                'M56 42 H78 M60 49 H74 M56 56 H80 M56 67 H77 M61 74 H81',
                'none',
                '#2874A6',
              ),
            ],
          ),
          _asset(
            'network-globe',
            'Networking',
            'الاتصال بالشبكة',
            'technology',
            ['networking', 'network', 'internet', 'شبكة', 'اتصال'],
            'Globe and client monitor illustrating network communication.',
            [
              _p(
                'M50 9 C74 9 91 26 91 50 S74 91 50 91 S9 74 9 50 S26 9 50 9 Z',
                '#DCECF6',
              ),
              _p(
                'M50 9 C29 28 29 72 50 91 M50 9 C71 28 71 72 50 91 M9 50 H91 M17 27 Q50 37 83 27 M17 73 Q50 63 83 73',
              ),
            ],
          ),
          _asset(
            'storage-database',
            'Data storage',
            'تخزين البيانات',
            'technology',
            ['storage', 'database', 'data', 'تخزين', 'بيانات'],
            'Layered database cylinder with a successful-write check badge.',
            [
              _p('M17 25 C17 8 83 8 83 25 V76 C83 94 17 94 17 76 Z', '#FFF0B3'),
              _p(
                'M17 25 C17 43 83 43 83 25 M17 43 C17 61 83 61 83 43 M17 60 C17 78 83 78 83 60',
              ),
              _p('M27 45 L27 49 M27 63 L27 67', 'none', '#B88327'),
            ],
          ),
          _asset(
            'url-link',
            'URL link',
            'رابط',
            'technology',
            ['urls', 'url', 'link', 'dependency', 'رابط', 'اعتماد'],
            'Two interlocking chain links representing a URL or dependency.',
            [
              _p(
                'M42 64 L31 75 C15 87 5 66 17 54 L37 34 C50 22 69 38 57 51 L52 56',
                '#E2EEDB',
              ),
              _p(
                'M58 36 L69 25 C85 13 95 34 83 46 L63 66 C50 78 31 62 43 49 L48 44',
                '#E2EEDB',
              ),
              _p('M38 62 L62 38', 'none', '#367C48'),
            ],
          ),
          _asset(
            'state-gear',
            'State management',
            'إدارة الحالة',
            'technology',
            ['state', 'management', 'settings', 'حالة', 'إدارة'],
            'Connected state nodes and directed transitions representing application state.',
            [
              _p(
                'M43 9 H57 L60 22 L70 27 L82 22 L91 36 L81 45 V55 L91 64 L82 78 L70 73 L60 78 L57 91 H43 L40 78 L30 73 L18 78 L9 64 L19 55 V45 L9 36 L18 22 L30 27 L40 22 Z',
                '#E8E0F5',
              ),
              _p('M67 50 A17 17 0 1 1 33 50 A17 17 0 1 1 67 50 Z', '#FFFFFF'),
            ],
          ),
          _asset(
            'package-box',
            'Reusable package',
            'حزمة قابلة لإعادة الاستخدام',
            'objects',
            ['package', 'packages', 'module', 'حزمة', 'حزم'],
            'An isometric package box with visible lid and side panels.',
            [
              _p('M12 31 L50 10 L88 31 V72 L50 94 L12 72 Z', '#FFF0B3'),
              _p(
                'M12 31 L50 53 L88 31 M50 53 V94 M31 21 L69 42 V57 L60 62 V47 L22 26',
                'none',
                '#367C48',
              ),
            ],
          ),
          _asset(
            'thinking-developer',
            'Thinking developer',
            'مطور يفكر',
            'people',
            ['developer', 'thinking', 'programmer', 'person', 'مطور', 'يفكر'],
            'A thoughtful developer with glasses, hand on chin and laptop; no text or logo.',
            [
              _p(
                'M9 92 L13 70 Q17 58 33 59 L50 62 Q59 65 64 82 L62 92 Z',
                '#8EB7CF',
              ),
              _p('M25 56 L25 65 Q33 71 42 64 L41 52 Z', '#F2D5BB'),
              _p(
                'M20 21 Q24 10 42 13 Q56 17 55 35 L53 48 Q48 61 35 59 Q21 58 18 42 Q10 41 13 34 L18 33 Z',
                '#F2D5BB',
              ),
              _p(
                'M18 34 Q11 22 20 16 Q21 7 31 10 Q41 6 49 13 Q60 15 57 30 L50 32 L46 23 Q36 30 24 25 L24 35 Z',
                '#353C46',
              ),
              _p(
                'M24 34 Q30 30 35 34 L34 42 Q29 46 24 41 Z M39 33 Q46 29 51 33 L49 41 Q43 44 39 40 Z M35 35 L39 34 M18 35 L24 36',
              ),
              _p(
                'M29 36 L29 38 M44 35 L44 37 M37 38 L36 45 L40 45 M31 50 Q37 53 42 49',
              ),
              _p(
                'M16 76 L32 82 L43 64 L43 53 Q44 47 48 49 L49 57 L51 53 Q56 51 56 56 L52 69 L42 87 Q38 94 30 92 L13 88',
                '#F2D5BB',
              ),
              _p('M12 73 L23 78 L19 89 L9 86', '#8EB7CF'),
              _p('M48 67 H89 Q93 67 91 73 L85 91 H43 Z', '#E1E7EB'),
              _p('M39 91 H92 L89 95 H38 Z', '#B9C7CF'),
              _p('M72 77 A3 3 0 1 1 66 77 A3 3 0 1 1 72 77 Z', '#FFFFFF'),
            ],
          ),
          _asset(
            'thought-bubble',
            'Thought bubble',
            'فقاعة تفكير',
            'objects',
            ['thought', 'question', 'bubble', 'تفكير', 'سؤال'],
            'A spacious cloud thought bubble with two trailing circles; put a short editable text element inside its upper 65 percent using free layout.',
            [
              _p(
                'M19 18 C17 8 36 6 42 13 C53 4 68 7 73 15 C89 10 98 25 89 35 C101 49 88 65 76 62 C66 73 48 69 44 64 C26 73 11 65 14 53 C1 46 4 29 17 28 Z',
                '#F3F6F8',
              ),
              _p('M30 78 A5 5 0 1 1 20 78 A5 5 0 1 1 30 78 Z', '#F3F6F8'),
              _p('M23 92 A3 3 0 1 1 17 92 A3 3 0 1 1 23 92 Z', '#F3F6F8'),
            ],
          ),
        ]
        .map((asset) {
          final svg = studioDetailedSvg[asset.element.concept];
          if (svg == null) return asset;
          return StudioAsset(
            element: asset.element,
            svg: svg,
            id: studioHash('$sketchStudioStyle\n$svg'),
            style: asset.style,
            model: 'built-in',
            createdAt: asset.createdAt,
          );
        })
        .toList(growable: false);

Map<String, dynamic> _p(
  String d, [
  String fill = 'none',
  String stroke = '#222222',
]) => {'d': d, 'fill': fill, 'stroke': stroke, 'width': 1.6};

StudioAsset _asset(
  String concept,
  String name,
  String ar,
  String category,
  List<String> tags,
  String description,
  List<Map<String, dynamic>> paths,
) {
  final raw = StudioAsset.fromDrawing(
    StudioElement(
      concept: concept,
      name: name,
      nameAr: ar,
      category: category,
      tags: tags,
      description: description,
      kind: 'vector',
    ),
    {'paths': paths},
    style: sketchStudioStyle,
    model: 'built-in',
  );
  final b = raw.naturalBounds;
  final svg = raw.svg.replaceFirst(
    'width="100" height="100" viewBox="0 0 100 100"',
    'width="${b.width}" height="${b.height}" viewBox="${b.left} ${b.top} ${b.width} ${b.height}"',
  );
  return StudioAsset(
    element: raw.element,
    svg: svg,
    id: studioHash('$sketchStudioStyle\n$svg'),
    style: sketchStudioStyle,
    model: 'built-in',
    createdAt: raw.createdAt,
  );
}

import 'package:mbsketch/features/automation/domain/video_style.dart';

import 'reference_layers.dart';

/// The same editable transfer diagram is used for all style comparisons.
Map<String, dynamic> transferReference(VideoStyle style) {
  return {
    'name': 'FTP',
    'zoom': 1,
    'hold': 1,
    'layers': [
      text('File Transfer Protocol', 54, 46, 580, 46),
      text('FTP', 796, 46, 110, 46, accent),
      path('M 4 5 L 846 5', 54, 112, 850, 10, detail),
      if (style == VideoStyle.neon || style == VideoStyle.technical) ...[
        path(
          'M 12 40 L 160 5 L 182 118 L 36 160 Z M 36 160 L 182 118 L 265 159 L 123 209 Z '
          'M 36 160 L 36 167 L 123 216 L 265 166 L 265 159 M 123 209 L 123 216 '
          'M 24 49 L 151 18 L 169 110 L 44 145 Z '
          'M 63 161 L 182 126 M 75 168 L 195 132 M 87 175 L 208 139 M 115 181 L 152 169 L 169 178 L 131 190 Z',
          28,
          161,
          275,
          222,
        ),
        path('M 3 13 L 26 25 L 9 47 M 33 40 L 65 32', 85, 216, 72, 50, accent),
        path(
          'M 4 94 C 44 94 47 9 102 9 M 88 1 L 102 9 L 89 22 '
          'M 4 104 C 49 104 58 26 81 30',
          270,
          186,
          110,
          109,
          accent,
        ),
        path(
          'M 8 68 L 8 43 L 57 29 L 76 41 L 157 18 L 157 67 '
          'M 8 68 L 8 167 L 156 123 L 189 57 L 40 97 L 8 167 '
          'M 44 95 L 44 57 L 129 34 L 129 72 M 57 68 L 112 53 M 57 80 L 97 69',
          377,
          153,
          196,
          171,
          detail,
        ),
        path(
          'M 4 7 C 61 7 66 86 105 86 M 90 74 L 105 86 L 90 97 '
          'M 14 22 C 44 22 59 96 86 96',
          578,
          210,
          110,
          100,
          accent,
        ),
        for (var i = 0; i < 3; i++) ...[
          path(
            '${i == 2 ? "M 6 47 L 135 8 L 218 44" : "M 46 35 L 6 47 M 177 23 L 218 44"} L 88 86 L 6 47 M 6 47 L 6 75 L 88 115 L 218 71 L 218 44 M 88 86 L 88 115 '
            'M 104 95 L 146 81 M 165 75 L 170 73 M 182 69 L 187 67 M 199 63 L 204 61',
            690,
            260 - i * 58,
            224,
            122,
          ),
          path(
            'M 4 4 L 10 7 M 19 11 L 25 14 M 34 18 L 40 21',
            706,
            321 - i * 58,
            46,
            26,
            accent,
          ),
        ],
        path(
          'M 14 3 L 14 25 M 3 14 L 25 14 M 192 118 L 192 144 M 179 131 L 205 131 '
          'M 53 185 L 80 177 M 64 194 L 115 179 M 131 175 L 146 171',
          361,
          151,
          212,
          199,
          detail,
        ),
      ] else ...[
        path(
          'M 22 166 L 22 29 Q 22 20 32 20 L 216 20 Q 226 20 226 30 L 226 166 Z '
          'M 22 166 L 4 192 Q 4 199 16 199 L 232 199 Q 244 199 244 192 L 226 166 '
          'M 92 181 L 156 181 M 40 38 L 208 38 L 208 147 L 40 147 Z',
          48,
          176,
          248,
          210,
        ),
        path('M 5 5 L 30 25 L 5 45 M 42 45 L 82 45', 127, 244, 89, 54, accent),
        path(
          'M 6 33 L 60 33 M 44 18 L 60 33 L 44 48',
          315,
          245,
          68,
          58,
          accent,
        ),
        path(
          'M 8 46 L 8 23 Q 8 15 16 15 L 67 15 L 87 34 L 174 34 Q 182 34 182 42 L 182 65 '
          'M 8 46 L 8 148 L 165 148 L 188 61 L 33 61 L 8 148',
          385,
          199,
          194,
          160,
          detail,
        ),
        path('M 4 10 L 73 10 M 2 24 L 49 24', 451, 285, 79, 32, detail),
        path(
          'M 6 33 L 60 33 M 44 18 L 60 33 L 44 48',
          582,
          245,
          68,
          58,
          accent,
        ),
        for (var i = 0; i < 3; i++) ...[
          path(
            'M 10 6 L 206 6 Q 212 6 212 12 L 212 49 Q 212 55 206 55 L 10 55 Q 4 55 4 49 L 4 12 Q 4 6 10 6 Z '
            'M 120 24 L 192 24 M 120 36 L 192 36',
            680,
            181 + i * 70,
            220,
            61,
          ),
          path(
            'M 4 8 L 11 8 M 24 8 L 31 8 M 44 8 L 51 8',
            699,
            203 + i * 70,
            58,
            16,
            accent,
          ),
        ],
      ],
      text('Client', 122, 418, 140, 39),
      text('Upload', 417, 418, 155, 39, detail),
      text('Server', 730, 418, 150, 39),
    ],
  };
}

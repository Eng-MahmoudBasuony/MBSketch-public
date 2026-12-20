/// Shift samples or container timestamps independently.
List<(String, List<String>)> shiftedAudioCases(String video) => [
  ('audioMismatch', ['-i', video, '-c:v', 'copy', '-af', 'adelay=250:all=1']),
  (
    'audioStartMismatch',
    [
      '-itsoffset',
      '0.25',
      '-i',
      video,
      '-i',
      video,
      '-map',
      '0:v',
      '-map',
      '1:a',
      '-c',
      'copy',
    ],
  ),
];

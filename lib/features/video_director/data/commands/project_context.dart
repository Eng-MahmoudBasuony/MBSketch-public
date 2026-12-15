part of '../project_director_tools.dart';

extension _ProjectContext on ProjectDirectorTools {
  Map<String, dynamic> _readContext() {
    final project = editor.state.project;
    if (project.id != _projectId || project.settings.size != _canvas) {
      throw const FormatException(directorChangedScopeMessage);
    }
    if (project.scenes.fold<int>(0, (n, s) => n + s.graphics.length) >
        directorMaxElements) {
      throw const FormatException('Project exceeds director context limit');
    }
    final currentPlan = identical(_preparedPlan?.project, project)
        ? _preparedPlan
        : identical(editor.state.plan?.project, project)
        ? editor.state.plan
        : null;
    return {
      'projectId': project.id,
      if (_automaticBackup != null) 'automaticOriginalBackup': _automaticBackup,
      'activeSceneId': editor.state.scene.id,
      'selectedGraphicIds': editor.state.selection.toList(),
      'editScope': _editScope.name,
      'title': project.title,
      'canvas': {
        'width': project.settings.size.width,
        'height': project.settings.size.height,
      },
      'duration': currentPlan?.duration,
      'sceneTimes': [
        for (final segment in currentPlan?.segments ?? <SceneSegment>[])
          {
            'sceneId': segment.plan.scene.id,
            'start': segment.contentStart,
            'end': segment.end,
          },
      ],
      'recording': _audio.narration.isNotEmpty
          ? {
              'source': 'projectTimeline',
              'operation': 'replace_drawings_or_explicit_automatic_reflow',
              'requiresRefresh':
                  _audio.version == null || !isCurrent(_audio.version!),
              'transcript': _audio.narration.map((n) => n.text).join(' '),
              'scenes': [
                for (final n in _audio.narration)
                  {
                    'sceneId': n.source.scene.id,
                    'start': n.source.start,
                    'duration': n.source.duration,
                    'transcript': n.text,
                    'clips': [
                      for (final c in n.source.clips)
                        {
                          'name': c.clip.name,
                          'start': c.start,
                          'duration': c.duration,
                        },
                    ],
                  },
              ],
            }
          : recording == null
          ? null
          : {
              'name': recording!.clip.clip.name,
              'duration': recording!.clip.sourceDuration,
              'transcript': recording!.text,
            },
      'scenes': [
        for (final s in project.scenes)
          {
            'id': s.id,
            'name': s.name,
            'hold': s.holdDuration,
            'hasAudio': s.audioClips.isNotEmpty,
            'cameraFocus': s.sourceJson[directorFocusKey],
            'narration': s.sourceJson['MBSketchStudio'] is Map
                ? (s.sourceJson['MBSketchStudio'] as Map)['narration']
                : null,
            'cameras': [for (final c in s.cameras) c.toJson()],
            'elements': [
              for (final g in s.graphics)
                {
                  'id': g.id,
                  'artworkRevisionIssue': directorArtworkRevisionIssue(g),
                  'kind': g.text != null
                      ? 'text'
                      : g.sourceJson['FlutterConnection'] is Map
                      ? 'connector'
                      : rasterArtwork(g) != null
                      ? 'image'
                      : 'vector',
                  'name': g.name,
                  'text': g.text,
                  'x': g.x,
                  'y': g.y,
                  'width': g.width,
                  'height': g.height,
                  'fontSize': g.fontSize,
                  'color':
                      '#${(g.color & 0xffffff).toRadixString(16).padLeft(6, '0')}',
                  'bold': g.bold,
                  'italic': g.italic,
                  'rotation': g.rotation * 180 / math.pi,
                  'delay': g.delay,
                  'duration': g.duration,
                  'locked': g.locked,
                  'visible': g.visible,
                  'groupId': g.groupId,
                  'synchronized': g.sourceJson[graphicSyncKey] is Map,
                  'hasRichText': g.formatRuns.isNotEmpty,
                },
            ],
          },
      ],
    };
  }
}

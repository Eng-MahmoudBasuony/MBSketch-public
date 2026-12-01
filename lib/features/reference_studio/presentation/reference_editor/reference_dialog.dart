import '../../application/animation/reference_animation_production.dart';
import '../../domain/reference_region_policy.dart';
import '../../domain/reference_scene_repair.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'widgets/reference_svg_preview.dart';

import 'package:file_picker/file_picker.dart';
import 'package:archive/archive.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../technical_studio/application/technical_board_composer.dart';
import '../../../technical_studio/application/technical_board_production.dart';
import '../../../project_files/data/project_store.dart';
import '../../../../l10n/app_strings.dart';
import '../../../../core/generation/contracts/studio_ai.dart';
import '../../application/reference_cubit.dart';
import '../../../design_profiles/presentation/profiles/widgets/profile_generation_session_panel.dart';
import '../../domain/reference_document.dart';
import '../../application/processing/reference_cutout.dart';
import '../cutout_editor/reference_cutout_dialog.dart';
import '../../data/reference_services.dart';
import '../../../design_profiles/domain/design_profile.dart';
import '../../../design_profiles/presentation/profiles/widgets/design_profile_picker.dart';
import '../../../../core/generation/domain/studio_design.dart';

Future<List<Scene>?> openReferenceStudio(
  BuildContext context, {
  required String projectId,
  required StudioAi planner,
  required String model,
  required Size canvas,
  required ArtworkStore artworks,
  String? initialReference,
  DesignProfile? initialProfile,
  String Function()? modelProvider,
  Future<List<Scene>?> Function()? onOpenScriptStudio,
}) async {
  final services = await createReferenceServices(
    regionPurpose: ReferenceRegionPurpose.completeTeachingUnits,
  );
  final (repository, images) = services;
  final vectorizer = createReferenceVectorizer();
  final cubit = ReferenceCubit(
    projectId: projectId,
    repository: repository,
    images: images,
    planner: planner,
    model: model,
    initialReference: initialReference,
    initialProfile: initialProfile,
    modelProvider: modelProvider,
    vectorizer: vectorizer,
    animationProduction: ReferenceAnimationProduction(
      repository: repository,
      images: images,
      planner: planner,
      vectorizer: vectorizer,
      artworks: artworks,
    ),
    technical: TechnicalBoardProduction(
      planner,
      TechnicalBoardComposer(artworks),
    ),
    canvas: canvas,
    initialTechnicalStyle: true,
  );
  if (!context.mounted) {
    await cubit.close();
    return null;
  }
  try {
    return await showDialog<List<Scene>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ReferenceDialog(
        cubit: cubit,
        canvas: canvas,
        onOpenScriptStudio: onOpenScriptStudio,
      ),
    );
  } finally {
    await cubit.close();
  }
}

class ReferenceDialog extends StatefulWidget {
  const ReferenceDialog({
    super.key,
    required this.cubit,
    required this.canvas,
    this.onOpenScriptStudio,
  });
  final Future<List<Scene>?> Function()? onOpenScriptStudio;
  final ReferenceCubit cubit;
  final Size canvas;
  @override
  State<ReferenceDialog> createState() => _ReferenceDialogState();
}

class _ReferenceDialogState extends State<ReferenceDialog> {
  final script = TextEditingController(), revision = TextEditingController();
  bool initialized = false, selecting = false, advanced = false;
  int sceneCount = 0, sceneTransition = 3;
  String? selected, vectorPreview, clearedScript, clearedRevision;
  Offset? start, end;
  ReferenceCubit get cubit => widget.cubit;
  @override
  void initState() {
    super.initState();
    cubit.load();
  }

  @override
  void dispose() {
    script.dispose();
    revision.dispose();
    super.dispose();
  }

  Future<String?> ask(String title) async {
    var text = '';
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr(title)),
        content: TextField(
          onChanged: (value) => text = value,
          autofocus: true,
          maxLines: 3,
          maxLength: 1000,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, text.trim()),
            child: Text(context.tr('Continue')),
          ),
        ],
      ),
    );
  }

  Future<void> addRegion(ReferenceBoard board) async {
    if (start == null || end == null) return;
    final r = Rect.fromPoints(start!, end!);
    if (r.width < .01 || r.height < .01) return;
    final name = await ask('Name this image region');
    if (name != null && name.isNotEmpty) {
      await cubit.addRegion(board.id, name, r);
    }
    if (mounted) {
      setState(() {
        selecting = false;
        start = null;
        end = null;
      });
    }
  }

  Widget preview(ReferenceBoard board) {
    final data = board.candidate ?? board.image;
    if (data == null) return const SizedBox.shrink();
    final bytes = base64Decode(data);
    final header = ByteData.sublistView(bytes);
    final aspect = header.getUint32(16) / header.getUint32(20);
    return Column(
      children: [
        if (board.candidate != null)
          Text(context.tr('Candidate preview — approved artwork is unchanged')),
        if (board.independentCandidate || board.independentAnimation)
          const LText(
            'Connections are added as separate editable elements when preparing the scene.',
          ),
        LayoutBuilder(
          builder: (context, box) => AspectRatio(
            aspectRatio: aspect,
            child: GestureDetector(
              onPanStart:
                  selecting &&
                      board.editableScene == null &&
                      board.editableCandidate == null
                  ? (d) {
                      setState(() {
                        start = Offset(
                          (d.localPosition.dx / box.maxWidth).clamp(0, 1),
                          (d.localPosition.dy / (box.maxWidth / aspect)).clamp(
                            0,
                            1,
                          ),
                        );
                        end = start;
                      });
                    }
                  : null,
              onPanUpdate:
                  selecting &&
                      board.editableScene == null &&
                      board.editableCandidate == null
                  ? (d) {
                      setState(
                        () => end = Offset(
                          (d.localPosition.dx / box.maxWidth).clamp(0, 1),
                          (d.localPosition.dy / (box.maxWidth / aspect)).clamp(
                            0,
                            1,
                          ),
                        ),
                      );
                    }
                  : null,
              onPanEnd:
                  selecting &&
                      board.editableScene == null &&
                      board.editableCandidate == null
                  ? (_) => addRegion(board)
                  : null,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(bytes, fit: BoxFit.fill, gaplessPlayback: true),
                  if (board.candidate == null)
                    for (final part in board.parts.where(
                      (p) => p.image != null || p.svg != null,
                    ))
                      Positioned(
                        left: part.crop.left * box.maxWidth,
                        top: part.crop.top * box.maxWidth / aspect,
                        width: part.crop.width * box.maxWidth,
                        height: part.crop.height * box.maxWidth / aspect,
                        child: part.svg != null
                            ? ReferenceSvgPreview(svg: part.svg!)
                            : Image.memory(
                                base64Decode(part.image!),
                                alignment: Alignment.topLeft,
                                fit: BoxFit.contain,
                              ),
                      ),
                  if (selecting)
                    CustomPaint(painter: _RegionPainter(start, end)),
                  if (advanced && !selecting && board.parts.isNotEmpty)
                    CustomPaint(
                      painter: _RegionPainter(null, null, parts: board.parts),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (board.candidate != null)
          FilledButton.icon(
            onPressed: cubit.state.busy ? null : () => cubit.approve(board.id),
            icon: const Icon(Icons.check),
            label: Text(
              context.tr(
                board.editableCandidate != null
                    ? 'Approve technical scene'
                    : 'Approve this image',
              ),
            ),
          ),
        if (board.editableCandidate != null || board.editableScene != null)
          Text(
            context.tr('Technical scene — code and elements remain editable.'),
          ),
        if (advanced &&
            board.approved &&
            board.candidate == null &&
            board.editableScene == null) ...[
          Text(
            context.tr(
              'Approved images convert automatically to SVG when added, ready for pen drawing. With regions, each region becomes a separate editable SVG.',
            ),
          ),
          if (board.parts.any((p) => p.svg != null))
            OutlinedButton.icon(
              onPressed: cubit.state.busy
                  ? null
                  : () => cubit.run(() async {
                      final archive = Archive();
                      final manifest = <Map<String, dynamic>>[];
                      for (var i = 0; i < board.parts.length; i++) {
                        final p = board.parts[i];
                        if (p.svg == null) continue;
                        final name =
                            '${(i + 1).toString().padLeft(2, '0')}_element.svg';
                        final bytes = utf8.encode(p.svg!);
                        archive.addFile(ArchiveFile(name, bytes.length, bytes));
                        manifest.add({
                          'file': name,
                          'name': p.name,
                          'crop': [
                            p.crop.left,
                            p.crop.top,
                            p.crop.width,
                            p.crop.height,
                          ],
                        });
                      }
                      final metadata = utf8.encode(
                        jsonEncode({
                          'board': board.title,
                          'coordinates': 'normalized, top-left',
                          'elements': manifest,
                        }),
                      );
                      archive.addFile(
                        ArchiveFile(
                          'placement.json',
                          metadata.length,
                          metadata,
                        ),
                      );
                      await FilePicker.saveFile(
                        fileName: 'scene-svg-elements.zip',
                        bytes: Uint8List.fromList(ZipEncoder().encode(archive)),
                        mimeType: 'application/zip',
                      );
                    }),
              icon: const Icon(Icons.folder_zip_outlined),
              label: Text(context.tr('Export approved SVG elements')),
            ),
          Wrap(
            spacing: 12,
            children: [
              if (board.parts.isEmpty)
                OutlinedButton.icon(
                  onPressed: cubit.state.busy
                      ? null
                      : () => cubit.suggestRegions(board.id),
                  icon: const Icon(Icons.auto_awesome_mosaic),
                  label: Text(context.tr('Suggest detailed element regions')),
                ),
              if (board.parts.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: cubit.state.busy
                      ? null
                      : () => cubit.traceRegions(board.id),
                  icon: const Icon(Icons.polyline),
                  label: Text(
                    context.tr('Convert regions to detailed SVG locally'),
                  ),
                ),
            ],
          ),
          Text(
            context.tr(
              'Adding converts approved images to SVG locally. New conversions remove near-white exterior backgrounds while preserving enclosed white areas. Review pale edges and shading before use.',
            ),
          ),
          OutlinedButton.icon(
            onPressed: cubit.state.busy
                ? null
                : () => setState(() => selecting = !selecting),
            icon: const Icon(Icons.crop),
            label: Text(
              context.tr(
                selecting
                    ? 'Drag over a region in the image'
                    : 'Select animation regions',
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ReferenceCubit, ReferenceState>(
    bloc: cubit,
    builder: (context, s) {
      if (s.loaded && !initialized) {
        script.text = s.document.script;
        sceneCount = s.document.requestedSceneCount;
        sceneTransition = s.document.boards.isEmpty
            ? 3
            : s.document.sceneTransition;
        initialized = true;
      }
      final doc = s.document;
      final board =
          doc.boards.where((b) => b.id == selected).firstOrNull ??
          doc.boards.firstOrNull;
      return PopScope(
        canPop: !s.busy,
        child: Dialog.fullscreen(
          child: Scaffold(
            appBar: AppBar(
              title: Text(context.tr('Visual reference studio')),
              automaticallyImplyLeading: false,
              actions: [
                if (widget.onOpenScriptStudio != null)
                  TextButton.icon(
                    onPressed: s.busy
                        ? null
                        : () async {
                            final scenes = await widget.onOpenScriptStudio!();
                            if (scenes != null && context.mounted) {
                              Navigator.pop(context, scenes);
                            }
                          },
                    icon: const Icon(Icons.article_outlined),
                    label: Text(context.tr('Script studio')),
                  ),
                IconButton(
                  onPressed: s.busy ? null : () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            body: Column(
              children: [
                if (s.busy) const LinearProgressIndicator(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1100),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              context.tr(
                                'Use your ChatGPT connection. Choose a visual reference once, then review each generated image before approval.',
                              ),
                            ),
                            Wrap(
                              spacing: 16,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (doc.reference != null)
                                  SizedBox(
                                    width: 220,
                                    height: 130,
                                    child: Image.memory(
                                      base64Decode(doc.reference!),
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                OutlinedButton.icon(
                                  onPressed: s.busy
                                      ? null
                                      : () async {
                                          final file = await pickBytes([
                                            'png',
                                            'jpg',
                                            'jpeg',
                                            'webp',
                                          ]);
                                          if (file != null) {
                                            await cubit.setReference(
                                              file.$1,
                                              file.$2,
                                            );
                                          }
                                        },
                                  icon: const Icon(
                                    Icons.add_photo_alternate_outlined,
                                  ),
                                  label: Text(
                                    context.tr('Choose visual reference'),
                                  ),
                                ),
                                DesignProfilePicker(
                                  profile: doc.profile,
                                  design:
                                      doc.profile?.design ??
                                      const StudioDesign(),
                                  enabled: !s.busy,
                                  onSelect: (choose) async {
                                    final snapshot = cubit.state.document;
                                    final profile = await choose();
                                    if (!context.mounted ||
                                        profile == null ||
                                        cubit.state.document != snapshot) {
                                      return;
                                    }
                                    await cubit.setProfile(profile);
                                  },
                                ),
                                if (doc.profile == null)
                                  Text(doc.referenceName),
                              ],
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: script,
                              minLines: 3,
                              maxLines: 7,
                              maxLength: 24000,
                              enabled: !s.busy,
                              decoration: InputDecoration(
                                labelText: context.tr('Video script'),
                                border: const OutlineInputBorder(),
                              ),
                            ),
                            if (cubit.technical != null)
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                value: doc.technicalStyle,
                                onChanged: s.busy || doc.profile != null
                                    ? null
                                    : (enabled) => cubit.setTechnicalStyle(
                                        enabled == true,
                                      ),
                                title: Text(
                                  context.tr(
                                    'Use technical teaching styles for new scenes',
                                  ),
                                ),
                                subtitle: Text(
                                  context.tr(
                                    doc.profile != null
                                        ? 'AI reference profiles use image artwork. Choose a single reference to enable technical teaching layouts.'
                                        : 'Configuration files, Dart code, device screens and diagnostics use editable text. Existing approved artwork is kept.',
                                  ),
                                ),
                              ),
                            Wrap(
                              spacing: 8,
                              children: [
                                TextButton.icon(
                                  onPressed: !s.loaded
                                      ? null
                                      : () async {
                                          final previousScript = script.text;
                                          final previousRevision =
                                              revision.text;
                                          if (await cubit.clearDraft() &&
                                              mounted) {
                                            clearedScript = previousScript;
                                            clearedRevision = previousRevision;
                                            setState(() {
                                              script.clear();
                                              revision.clear();
                                              selected = null;
                                              vectorPreview = null;
                                              selecting = false;
                                              start = null;
                                              end = null;
                                            });
                                          }
                                        },
                                  icon: const Icon(Icons.clear_all),
                                  label: Text(context.tr('Clear prompt')),
                                ),
                                if (cubit.canUndoClear)
                                  TextButton.icon(
                                    onPressed: () async {
                                      final restored = await cubit.undoClear();
                                      if (restored && mounted) {
                                        setState(() {
                                          script.text =
                                              clearedScript ??
                                              cubit.state.document.script;
                                          revision.text = clearedRevision ?? '';
                                          selected = null;
                                        });
                                      }
                                    },
                                    icon: const Icon(Icons.undo),
                                    label: Text(context.tr('Undo clear')),
                                  ),
                              ],
                            ),
                            Text(
                              context.tr(
                                'Clears the prompt and unapproved scenes; keeps the reference and approved artwork.',
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 16,
                              runSpacing: 12,
                              children: [
                                SizedBox(
                                  width: 230,
                                  child: DropdownButtonFormField<int>(
                                    isExpanded: true,
                                    key: ValueKey(
                                      'reference-scene-count-$sceneCount',
                                    ),
                                    initialValue: sceneCount,
                                    decoration: InputDecoration(
                                      labelText: context.tr('Number of scenes'),
                                    ),
                                    items: [
                                      DropdownMenuItem(
                                        value: 0,
                                        child: Text(
                                          context.tr('From the script'),
                                        ),
                                      ),
                                      for (var i = 1; i <= 6; i++)
                                        DropdownMenuItem(
                                          value: i,
                                          child: Text('$i'),
                                        ),
                                    ],
                                    onChanged: s.busy
                                        ? null
                                        : (value) => setState(
                                            () => sceneCount = value!,
                                          ),
                                  ),
                                ),
                                SizedBox(
                                  width: 290,
                                  child: DropdownButtonFormField<int>(
                                    isExpanded: true,
                                    key: ValueKey(
                                      'reference-scene-transition-$sceneTransition',
                                    ),
                                    initialValue: sceneTransition,
                                    decoration: InputDecoration(
                                      labelText: context.tr('Between scenes'),
                                    ),
                                    items: [
                                      for (final item in {
                                        0: 'Project transition',
                                        1: 'Cut to an empty board',
                                        2: 'Fade to an empty board',
                                        3: 'Wipe to an empty board',
                                      }.entries)
                                        DropdownMenuItem(
                                          value: item.key,
                                          child: Text(context.tr(item.value)),
                                        ),
                                    ],
                                    onChanged: s.busy
                                        ? null
                                        : (value) async {
                                            setState(
                                              () => sceneTransition = value!,
                                            );
                                            await cubit.setSceneTransition(
                                              value!,
                                            );
                                            if (mounted) {
                                              setState(
                                                () => sceneTransition = cubit
                                                    .state
                                                    .document
                                                    .sceneTransition,
                                              );
                                            }
                                          },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              context.tr(
                                'Each scene is composed and approved independently, then added in order.',
                              ),
                            ),
                            if (doc.boards.any((b) => b.approved))
                              Text(
                                context.tr(
                                  'Planning again keeps approved scenes and adds a new plan. Use Add scene to continue the current sequence.',
                                ),
                              ),
                            const SizedBox(height: 8),
                            FilledButton(
                              onPressed:
                                  s.busy || doc.reference == null || !s.loaded
                                  ? null
                                  : () async {
                                      await cubit.plan(
                                        script.text,
                                        sceneCount: sceneCount,
                                        transition: sceneTransition,
                                      );
                                      if (mounted) {
                                        setState(() {
                                          selected = cubit.state.document.boards
                                              .where((b) => !b.approved)
                                              .firstOrNull
                                              ?.id;
                                        });
                                      }
                                    },
                              child: Text(context.tr('Plan reference scenes')),
                            ),
                            if (s.message.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(context.tr(s.message)),
                              ),
                            if (s.busy)
                              TextButton(
                                onPressed: cubit.cancelGeneration,
                                child: Text(
                                  context.tr('Stop image generation'),
                                ),
                              ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final b in doc.boards)
                                  ChoiceChip(
                                    avatar: Icon(
                                      b.approved
                                          ? Icons.check_circle
                                          : b.candidate != null
                                          ? Icons.preview
                                          : Icons.image_outlined,
                                      size: 18,
                                    ),
                                    label: Text(
                                      '${doc.boards.indexOf(b) + 1}. ${b.title}',
                                    ),
                                    selected: board?.id == b.id,
                                    onSelected: s.busy
                                        ? null
                                        : (_) => setState(() {
                                            selected = b.id;
                                            selecting = false;
                                            start = null;
                                            end = null;
                                            revision.clear();
                                          }),
                                  ),
                              ],
                            ),
                            OutlinedButton.icon(
                              onPressed:
                                  s.busy || !s.loaded || doc.reference == null
                                  ? null
                                  : () async {
                                      final brief = await ask(
                                        'Describe the next scene',
                                      );
                                      if (brief == null ||
                                          brief.isEmpty ||
                                          !mounted) {
                                        return;
                                      }
                                      final countBefore =
                                          cubit.state.document.boards.length;
                                      await cubit.addScene(
                                        brief,
                                        transition: sceneTransition,
                                      );
                                      if (mounted &&
                                          cubit.state.document.boards.length >
                                              countBefore) {
                                        setState(() {
                                          selected = cubit
                                              .state
                                              .document
                                              .boards
                                              .last
                                              .id;
                                          revision.clear();
                                          selecting = false;
                                          start = null;
                                          end = null;
                                        });
                                      }
                                    },
                              icon: const Icon(Icons.add),
                              label: Text(context.tr('Add scene')),
                            ),
                            if (doc.boards.isNotEmpty)
                              Text(
                                '${context.tr('Approved scenes')}: ${doc.boards.where((b) => b.approved).length} / ${doc.boards.length}. ${context.tr('Only approved scenes are added.')}',
                              ),
                            if (board != null) ...[
                              const SizedBox(height: 14),
                              Text(board.prompt),
                              const SizedBox(height: 12),
                              preview(board),
                              if (board.parts.isEmpty) ...[
                                TextField(
                                  controller: revision,
                                  enabled: !s.busy,
                                  maxLength: 1000,
                                  decoration: InputDecoration(
                                    labelText: context.tr(
                                      doc.technicalStyle &&
                                              (board.editableScene != null ||
                                                  board.image == null)
                                          ? 'Describe a scene revision'
                                          : 'Describe an image revision',
                                    ),
                                  ),
                                ),
                                if (cubit.hasPendingBoardGeneration(board.id))
                                  ProfileGenerationSessionPanel(
                                    session: cubit.boardGeneration(board.id)!,
                                    onResume:
                                        s.busy ||
                                            !cubit.canResumeBoardGeneration(
                                              board.id,
                                            )
                                        ? null
                                        : () =>
                                              cubit.resumeGeneration(board.id),
                                    onRestart: s.busy
                                        ? null
                                        : () => cubit.restartGeneration(
                                            board.id,
                                            revision.text,
                                          ),
                                  )
                                else
                                  FilledButton.icon(
                                    onPressed: s.busy
                                        ? null
                                        : () => cubit.generate(
                                            board.id,
                                            revision.text,
                                          ),
                                    icon: const Icon(Icons.auto_awesome),
                                    label: Text(
                                      context.tr(
                                        doc.technicalStyle &&
                                                (board.editableScene != null ||
                                                    board.image == null)
                                            ? (board.image == null
                                                  ? 'Generate scene with reference'
                                                  : 'Propose scene revision')
                                            : (board.image == null
                                                  ? 'Generate image with reference'
                                                  : 'Propose image revision'),
                                      ),
                                    ),
                                  ),
                              ],
                              for (final part
                                  in advanced ? board.parts : <ReferencePart>[])
                                Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Column(
                                      children: [
                                        ListTile(
                                          title: Text(part.name),
                                          trailing: Wrap(
                                            children: [
                                              IconButton(
                                                tooltip: context.tr(
                                                  'Isolate element',
                                                ),
                                                icon: const Icon(
                                                  Icons.content_cut,
                                                ),
                                                onPressed:
                                                    s.busy ||
                                                        part.candidate != null
                                                    ? null
                                                    : () async {
                                                        final source =
                                                            await cubit
                                                                .cutoutSource(
                                                                  board.id,
                                                                  part.id,
                                                                );
                                                        if (!context.mounted) {
                                                          return;
                                                        }
                                                        final contours =
                                                            await showDialog<
                                                              List<List<Offset>>
                                                            >(
                                                              context: context,
                                                              builder: (_) =>
                                                                  ReferenceCutoutDialog(
                                                                    source:
                                                                        source,
                                                                    initial: part
                                                                        .contours,
                                                                    name: part
                                                                        .name,
                                                                  ),
                                                            );
                                                        if (contours != null &&
                                                            mounted) {
                                                          await cubit.setCutout(
                                                            board.id,
                                                            part.id,
                                                            contours,
                                                          );
                                                        }
                                                      },
                                              ),
                                              IconButton(
                                                tooltip: context.tr(
                                                  'Revise selected element',
                                                ),
                                                onPressed: s.busy
                                                    ? null
                                                    : () async {
                                                        final value = await ask(
                                                          doc.technicalStyle &&
                                                                  (board.editableScene !=
                                                                          null ||
                                                                      board.image ==
                                                                          null)
                                                              ? 'Describe a scene revision'
                                                              : 'Describe an image revision',
                                                        );
                                                        if (value != null) {
                                                          await cubit
                                                              .revisePart(
                                                                board.id,
                                                                part.id,
                                                                value,
                                                              );
                                                        }
                                                      },
                                                icon: const Icon(
                                                  Icons.edit_outlined,
                                                ),
                                              ),
                                              IconButton(
                                                tooltip: context.tr(
                                                  'Remove region',
                                                ),
                                                onPressed: s.busy
                                                    ? null
                                                    : () => cubit.removeRegion(
                                                        board.id,
                                                        part.id,
                                                      ),
                                                icon: const Icon(Icons.close),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (part.svg == null)
                                          Text(
                                            context.tr(
                                              'Converts automatically to SVG when added.',
                                            ),
                                          ),
                                        if (part.svgCandidate != null ||
                                            part.svg != null) ...[
                                          TextButton.icon(
                                            onPressed: () => setState(
                                              () => vectorPreview =
                                                  vectorPreview == part.id
                                                  ? null
                                                  : part.id,
                                            ),
                                            icon: const Icon(Icons.preview),
                                            label: Text(
                                              context.tr('Review SVG detail'),
                                            ),
                                          ),
                                          if (vectorPreview == part.id)
                                            SizedBox(
                                              height: 240,
                                              child: ReferenceSvgPreview(
                                                svg:
                                                    (part.svgCandidate ??
                                                    part.svg)!,
                                              ),
                                            ),
                                          Text(
                                            context.tr(
                                              part.svgCandidate != null
                                                  ? 'Vector preview — not yet approved'
                                                  : 'Approved SVG element',
                                            ),
                                          ),
                                          if (part.svgCandidate != null)
                                            FilledButton(
                                              onPressed: s.busy
                                                  ? null
                                                  : () => cubit.acceptSvg(
                                                      board.id,
                                                      part.id,
                                                    ),
                                              child: Text(
                                                context.tr(
                                                  'Approve SVG element',
                                                ),
                                              ),
                                            ),
                                        ],
                                        if (cubit.hasPendingPartGeneration(
                                          board.id,
                                          part.id,
                                        ))
                                          ProfileGenerationSessionPanel(
                                            session: cubit.partGeneration(
                                              board.id,
                                              part.id,
                                            )!,
                                            onResume:
                                                s.busy ||
                                                    !cubit
                                                        .canResumePartGeneration(
                                                          board.id,
                                                          part.id,
                                                        )
                                                ? null
                                                : () => cubit
                                                      .resumePartGeneration(
                                                        board.id,
                                                        part.id,
                                                      ),
                                            onRestart: s.busy
                                                ? null
                                                : () async {
                                                    final instruction =
                                                        await ask(
                                                          context.tr(
                                                            'Describe an image revision',
                                                          ),
                                                        );
                                                    if (instruction != null &&
                                                        instruction
                                                            .trim()
                                                            .isNotEmpty) {
                                                      await cubit
                                                          .restartPartGeneration(
                                                            board.id,
                                                            part.id,
                                                            instruction,
                                                          );
                                                    }
                                                  },
                                          ),
                                        if (part.candidate != null) ...[
                                          SizedBox(
                                            height: 180,
                                            child: Image.memory(
                                              base64Decode(part.candidate!),
                                            ),
                                          ),
                                          FilledButton(
                                            onPressed: s.busy
                                                ? null
                                                : () => cubit.acceptPart(
                                                    board.id,
                                                    part.id,
                                                  ),
                                            child: Text(
                                              context.tr(
                                                'Approve element revision',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (s.message.isNotEmpty)
                  Padding(
                    key: const ValueKey('reference-action-message'),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 130),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              context.tr(s.message),
                              textAlign: TextAlign.center,
                            ),
                            if (s.generationFailure != null) ...[
                              Text(
                                context.tr('Stage: {stage}', {
                                  'stage': context.tr(
                                    s.generationFailure!.stageLabel,
                                  ),
                                }),
                              ),
                              SelectableText(
                                context.tr('Diagnostic code: {code}', {
                                  'code': s.generationFailure!.code,
                                }),
                              ),
                            ],
                            if (s.details?.isNotEmpty ?? false)
                              Text(s.details!, textAlign: TextAlign.center),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (doc.boards.any((b) => b.approved))
                  TextButton.icon(
                    onPressed: s.busy
                        ? null
                        : () => setState(() {
                            advanced = !advanced;
                            selecting = false;
                          }),
                    icon: Icon(advanced ? Icons.expand_less : Icons.tune),
                    label: Text(context.tr('Advanced adjustments')),
                  ),
                if (advanced &&
                    doc.boards.any(
                      (b) => b.approved && b.editableScene == null,
                    ))
                  TextButton.icon(
                    onPressed: s.busy
                        ? null
                        : () async {
                            await cubit.repairApprovedArtwork();
                            if (!context.mounted ||
                                cubit.state.message.isNotEmpty) {
                              return;
                            }
                            final scenes = await cubit.prepareScenes(
                              widget.canvas,
                            );
                            if (scenes != null && context.mounted) {
                              Navigator.pop(context, [
                                for (final scene in scenes)
                                  Scene.fromJson({
                                    ...scene.toJson(),
                                    referenceRepairKey: true,
                                  }),
                              ]);
                            }
                          },
                    icon: const Icon(Icons.auto_fix_high),
                    label: Text(
                      context.tr('Repair and update approved artwork'),
                    ),
                  ),
                if (s.preparation case final progress?) ...[
                  Text(
                    '${context.tr('Scene')} ${progress.scene} / ${progress.total} — '
                    '${context.tr(progress.stage == ReferencePreparationStage.separating ? 'Separating elements' : 'Converting elements to SVG')}'
                    '${progress.elements > 0 ? ' (${progress.element}/${progress.elements})' : ''}',
                  ),
                  TextButton(
                    onPressed: cubit.cancelPreparation,
                    child: Text(context.tr('Stop preparation')),
                  ),
                ] else
                  Text(
                    context.tr(
                      'Technical scenes already contain editable elements. Image boards are separated and converted as needed. Completed work is reused.',
                    ),
                  ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: FilledButton.icon(
                      onPressed: s.busy || !doc.boards.any((b) => b.approved)
                          ? null
                          : () async {
                              final scenes = await cubit.prepareScenes(
                                widget.canvas,
                                separateElements: true,
                              );
                              if (scenes != null && context.mounted) {
                                Navigator.pop(context, scenes);
                              }
                            },
                      icon: s.busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.playlist_add_check),
                      label: Text(
                        context.tr(
                          s.busy
                              ? 'Processing…'
                              : 'Prepare and add approved scenes',
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _RegionPainter extends CustomPainter {
  _RegionPainter(this.start, this.end, {this.parts = const []});
  final Offset? start, end;
  final List<ReferencePart> parts;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final p in parts) {
      if (p.contours.isNotEmpty) {
        canvas.save();
        canvas.translate(p.crop.left * size.width, p.crop.top * size.height);
        canvas.drawPath(
          cutoutPath(
            p.contours,
            Size(p.crop.width * size.width, p.crop.height * size.height),
          ),
          paint,
        );
        canvas.restore();
      } else {
        canvas.drawRect(
          Rect.fromLTWH(
            p.crop.left * size.width,
            p.crop.top * size.height,
            p.crop.width * size.width,
            p.crop.height * size.height,
          ),
          paint,
        );
      }
    }
    if (start != null && end != null) {
      canvas.drawRect(
        Rect.fromPoints(
          Offset(start!.dx * size.width, start!.dy * size.height),
          Offset(end!.dx * size.width, end!.dy * size.height),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RegionPainter old) => true;
}

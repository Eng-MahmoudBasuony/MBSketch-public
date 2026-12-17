import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../project_files/presentation/recent_projects/recent_projects_cubit.dart';
import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/feedback/app_feedback.dart';
import '../project_preview_service.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

import 'recent_project_card.dart';
import 'recent_projects_grid.dart';

export 'project_preview.dart' show ProjectPreview;

part 'recent_project_actions.dart';
part 'recent_projects_header.dart';
part 'recent_project_list.dart';

class RecentProjects extends StatefulWidget {
  const RecentProjects({
    super.key,
    required this.cubit,
    required this.onOpen,
    required this.onReveal,
    this.canReveal = false,
    this.visualCards = false,
    this.resolvePreview,
    this.previewRevision,
  });
  final RecentProjectsCubit cubit;
  final Future<void> Function(DoodleProject) onOpen;
  final Future<void> Function(String) onReveal;
  final bool canReveal, visualCards;
  final Future<DoodleProject> Function(DoodleProject)? resolvePreview;
  final Future<String> Function(DoodleProject)? previewRevision;

  @override
  State<RecentProjects> createState() => _RecentProjectsState();
}

class _RecentProjectsState extends State<RecentProjects> {
  late final previews = ProjectPreviewService(
    resolve: (p) async => await widget.resolvePreview?.call(p) ?? p,
    revision: (p) async => await widget.previewRevision?.call(p) ?? '',
  );
  String query = '';
  RecentProjectsCubit get cubit => widget.cubit;
  bool get canReveal => widget.canReveal;
  Future<void> Function(DoodleProject) get onOpen => widget.onOpen;
  Future<void> Function(String) get onReveal => widget.onReveal;

  @override
  void dispose() {
    previews.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<RecentProjectsCubit, RecentProjectsState>(
        bloc: cubit,
        listener: (context, state) {
          if (state.error.isNotEmpty) {
            AppFeedback.show(
              context,
              context.localizeMessage(state.error),
              id: 'recent-projects',
              kind: FeedbackKind.error,
            );
          }
        },
        builder: (context, state) {
          final indices = widget.visualCards
              ? [
                  for (var i = 0; i < state.projects.length; i++)
                    if (state.projects[i].title.toLowerCase().contains(query))
                      i,
                ]
              : const <int>[];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RecentProjectsHeader(
                count: state.projects.length,
                onClear: state.busy || state.projects.isEmpty
                    ? null
                    : () => _remove(context, null),
                onSearch: widget.visualCards
                    ? (value) =>
                          setState(() => query = value.trim().toLowerCase())
                    : null,
              ),
              if (widget.visualCards && query.isNotEmpty && indices.isEmpty)
                Padding(
                  padding: EdgeInsets.all(24),
                  child: AppText(context.l10n.noMatchingProjects),
                ),
              if (state.error.isNotEmpty)
                AppButton.textIcon(
                  onPressed: state.busy ? null : cubit.load,
                  icon: const Icon(Icons.refresh),
                  label: AppText(context.localizeMessage(state.error)),
                ),
              if (state.projects.isEmpty && state.error.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: AppText(
                    context.l10n.noRecentProjectsOpenProjectAddItHere,
                    textAlign: TextAlign.center,
                  ),
                ),
              _RecentProjectList(
                state: state,
                indices: indices,
                visual: widget.visualCards,
                canReveal: canReveal,
                previews: previews,
                cubit: cubit,
                onOpen: onOpen,
                onAction: _select,
                filtered: query.isNotEmpty,
              ),
            ],
          );
        },
      );
}

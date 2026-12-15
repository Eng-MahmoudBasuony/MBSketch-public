import '../../../design_system/presentation/feedback/app_feedback.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/sessions/library_cubit.dart';
import '../../../../core/rendering/library_graphic_validator.dart';
import '../../../../l10n/app_strings.dart';
import 'widgets/library_item_menu.dart';
import '../../../image_elements/presentation/svg_guide/svg_guide_dialog.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_text.dart';

class LibrarySearchState {
  const LibrarySearchState({this.query = '', this.limit = 20});
  final String query;
  final int limit;
  LibrarySearchState copyWith({String? query, int? limit}) =>
      LibrarySearchState(
        query: query ?? this.query,
        limit: limit ?? this.limit,
      );
}

class LibrarySearchCubit extends Cubit<LibrarySearchState> {
  LibrarySearchCubit() : super(const LibrarySearchState());
  void search(String value) {
    final query = value.trim().toLowerCase();
    if (query != state.query) emit(state.copyWith(query: query, limit: 20));
  }

  void loadMore() => emit(state.copyWith(limit: state.limit + 20));
}

class LibraryManager extends StatelessWidget {
  const LibraryManager({
    super.key,
    required this.library,
    required this.onImport,
    required this.validator,
  });
  final LibraryCubit library;
  final Future<void> Function() onImport;
  final LibraryGraphicValidator validator;

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (_) {
      if (context.mounted) {
        AppFeedback.show(
          context,
          context.l10n.unableUpdateLibraryPleaseTryAgain,
          kind: FeedbackKind.error,
        );
      }
    }
  }

  Future<void> _cleanup(BuildContext context) async {
    await _run(context, () async {
      final result = await library.cleanupInvalidGraphics(validator.isValid);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AppDialog.alert(
          title: AppText(context.l10n.libraryCleanup),
          content: result.removed.isEmpty
              ? AppText(context.l10n.noInvalidGraphicsFound)
              : SizedBox(
                  width: 420,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        context.l10n.removedInvalidGraphics(
                          result.removed.length,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final graphic in result.removed)
                        AppText(
                          graphic.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
          actions: [
            AppButton.text(
              onPressed: () => Navigator.pop(dialogContext),
              child: AppText(context.l10n.close),
            ),
          ],
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => LibrarySearchCubit(),
    child: AppDialog.surface(
      child: SizedBox(
        width: 840,
        height: 620,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppText(
                      context.l10n.manageLibrary,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  AppIconButton(
                    tooltip: context.l10n.close,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              AppText(
                context
                    .l10n
                    .libraryChangesDoNotRemoveGraphicsAlreadyPlacedScenes,
              ),
              const SizedBox(height: 16),
              Builder(
                builder: (context) => AppTextField(
                  onChanged: (value) {
                    context.read<LibrarySearchCubit>().search(value);
                    if (library.supportsPaging) {
                      unawaited(library.searchGraphics(value));
                    }
                  },
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: context.l10n.searchLibrary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              BlocBuilder<LibraryCubit, LibraryState>(
                bloc: library,
                builder: (context, state) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    AppButton.secondaryIcon(
                      onPressed: state.busy
                          ? null
                          : () => _run(context, onImport),
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: AppText(context.l10n.importSvg),
                    ),
                    const SvgGuideButton(),
                    AppButton.secondaryIcon(
                      onPressed: state.busy ? null : () => _cleanup(context),
                      icon: const Icon(Icons.cleaning_services_outlined),
                      label: AppText(context.l10n.scanClean),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: BlocBuilder<LibraryCubit, LibraryState>(
                  bloc: library,
                  builder: (context, state) =>
                      BlocBuilder<LibrarySearchCubit, LibrarySearchState>(
                        builder: (context, search) {
                          final matches = state.graphics
                              .where(
                                (g) =>
                                    g.name.toLowerCase().contains(search.query),
                              )
                              .toList();
                          final graphics = library.supportsPaging
                              ? matches
                              : matches.take(search.limit).toList();
                          if (graphics.isEmpty) {
                            return Center(
                              child: AppText(context.l10n.noSavedGraphicsFound),
                            );
                          }
                          return Column(
                            children: [
                              Expanded(
                                child: GridView.builder(
                                  key: ValueKey(search.query),
                                  gridDelegate:
                                      const SliverGridDelegateWithMaxCrossAxisExtent(
                                        maxCrossAxisExtent: 210,
                                        mainAxisSpacing: 12,
                                        crossAxisSpacing: 12,
                                        mainAxisExtent: 180,
                                      ),
                                  itemCount: graphics.length,
                                  itemBuilder: (context, index) {
                                    final graphic = graphics[index];
                                    return Card(
                                      clipBehavior: Clip.antiAlias,
                                      child: Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: Column(
                                          children: [
                                            Expanded(
                                              child: Center(
                                                child: graphic.svg == null
                                                    ? AppText(
                                                        graphic.text ?? '',
                                                      )
                                                    : AppImage.svgString(
                                                        graphic.svg!,
                                                        fit: BoxFit.contain,
                                                        errorBuilder:
                                                            (
                                                              _,
                                                              _,
                                                              _,
                                                            ) => const Icon(
                                                              Icons
                                                                  .broken_image_outlined,
                                                            ),
                                                      ),
                                              ),
                                            ),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: AppText(
                                                    graphic.name,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                if (!state.busy)
                                                  LibraryItemMenu(
                                                    name: graphic.name,
                                                    onRename: (name) => _run(
                                                      context,
                                                      () =>
                                                          library.renameGraphic(
                                                            graphic.id,
                                                            name,
                                                          ),
                                                    ),
                                                    onDelete: () => _run(
                                                      context,
                                                      () =>
                                                          library.removeGraphic(
                                                            graphic.id,
                                                          ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              if (graphics.length < matches.length ||
                                  state.hasMoreGraphics)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: AppButton.secondaryIcon(
                                    onPressed: () {
                                      if (library.supportsPaging) {
                                        unawaited(library.loadMoreGraphics());
                                      } else if (graphics.length <
                                          matches.length) {
                                        context
                                            .read<LibrarySearchCubit>()
                                            .loadMore();
                                      }
                                    },
                                    icon: const Icon(Icons.expand_more),
                                    label: AppText(
                                      context.l10n.loadMoreGraphics,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

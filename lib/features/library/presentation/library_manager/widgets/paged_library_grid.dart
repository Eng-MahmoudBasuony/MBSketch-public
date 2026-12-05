import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class LibraryBatchState {
  const LibraryBatchState({
    this.visible = 20,
    this.loading = false,
    this.loadFailed = false,
  });
  final int visible;
  final bool loading, loadFailed;
  LibraryBatchState copyWith({int? visible, bool? loading, bool? loadFailed}) =>
      LibraryBatchState(
        visible: visible ?? this.visible,
        loading: loading ?? this.loading,
        loadFailed: loadFailed ?? this.loadFailed,
      );
}

class LibraryBatchCubit extends Cubit<LibraryBatchState> {
  LibraryBatchCubit() : super(const LibraryBatchState());
  Future<void> loadMore({
    int? itemCount,
    Future<void> Function()? onLoadMore,
  }) async {
    if (isClosed || state.loading) return;
    if (itemCount == null || state.visible < itemCount) {
      emit(state.copyWith(visible: state.visible + 20, loadFailed: false));
      return;
    }
    emit(state.copyWith(loading: true, loadFailed: false));
    try {
      await onLoadMore?.call();
      if (!isClosed) {
        emit(state.copyWith(visible: state.visible + 20, loading: false));
      }
    } catch (_) {
      if (!isClosed) emit(state.copyWith(loading: false, loadFailed: true));
    }
  }
}

/// Changing the widget key resets both the batch and scroll position.
class PagedLibraryGrid extends StatelessWidget {
  const PagedLibraryGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.hasMore = false,
    this.onLoadMore,
  });
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final bool hasMore;
  final Future<void> Function()? onLoadMore;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => LibraryBatchCubit(),
    child: BlocBuilder<LibraryBatchCubit, LibraryBatchState>(
      builder: (context, state) => Column(
        children: [
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(10),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: itemCount < state.visible ? itemCount : state.visible,
              itemBuilder: itemBuilder,
            ),
          ),
          if (state.loadFailed)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Semantics(
                liveRegion: true,
                child: AppText(
                  context.l10n.couldNotLoadMoreGraphicsTryAgain,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
          if (state.visible < itemCount || hasMore)
            AppButton.textIcon(
              onPressed: state.loading
                  ? null
                  : () => context.read<LibraryBatchCubit>().loadMore(
                      itemCount: itemCount,
                      onLoadMore: onLoadMore,
                    ),
              icon: const Icon(Icons.expand_more),
              label: AppText(context.l10n.loadMoreGraphics),
            ),
        ],
      ),
    ),
  );
}

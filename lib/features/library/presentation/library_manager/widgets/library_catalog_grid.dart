import 'built_in_asset_preview.dart';
import '../../../../../core/rendering/local_trace_svg.dart';

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import 'library_item_menu.dart';
import 'paged_library_grid.dart';
import '../../../../design_system/presentation/images/app_image.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Filtered catalog presentation. The consumer owns mutations and feedback;
/// the existing grid owns its local batch and scroll state.
class LibraryCatalogGrid extends StatelessWidget {
  const LibraryCatalogGrid({
    super.key,
    required this.catalog,
    required this.graphics,
    required this.tab,
    required this.filter,
    required this.hasMore,
    required this.onAddBuiltIn,
    required this.onAddSaved,
    this.onRenameSaved,
    this.onDeleteSaved,
    required this.onLoadMore,
  }) : assert((onRenameSaved == null) == (onDeleteSaved == null));

  final List<Map<String, dynamic>> catalog;
  final List<Graphic> graphics;
  final int tab;
  final String filter;
  final bool hasMore;
  final Future<void> Function(Map<String, dynamic>) onAddBuiltIn;
  final ValueChanged<Graphic> onAddSaved;
  final Future<void> Function(Graphic, String)? onRenameSaved;
  final Future<void> Function(Graphic)? onDeleteSaved;
  final Future<void> Function() onLoadMore;

  @override
  Widget build(BuildContext context) {
    final builtIn = catalog
        .where(
          (v) =>
              v['category'] == (tab == 0 ? 'Shapes' : 'Graphics') &&
              (v['name'].toString().toLowerCase().contains(filter) ||
                  context
                      .localizeMessage(v['name'].toString())
                      .toLowerCase()
                      .contains(filter)),
        )
        .toList();
    final saved = tab == 1
        ? graphics.where((g) => g.name.toLowerCase().contains(filter)).toList()
        : <Graphic>[];
    return PagedLibraryGrid(
      key: ValueKey((tab, filter)),
      itemCount: builtIn.length + saved.length,
      hasMore: tab == 1 && hasMore,
      onLoadMore: onLoadMore,
      itemBuilder: (context, index) {
        if (index < builtIn.length) {
          final item = builtIn[index];
          return Card(
            child: InkWell(
              onTap: () => onAddBuiltIn(item),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    Expanded(
                      child: ColoredBox(
                        color: Colors.white,
                        child: item['reveal'] == contourPaintReveal
                            ? BuiltInAssetPreview(asset: item['asset'])
                            : Center(child: AppImage.svgAsset(item['asset'])),
                      ),
                    ),
                    const SizedBox(height: 6),
                    AppText(
                      context.localizeMessage(item['name']),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        final g = saved[index - builtIn.length];
        return Card(
          child: InkWell(
            onTap: () => onAddSaved(g),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  Expanded(
                    child: ColoredBox(
                      color: Colors.white,
                      child: Center(
                        child: g.svg == null
                            ? AppText(g.text ?? '')
                            : AppImage.svgString(g.svg!),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: AppText(
                          g.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (onRenameSaved != null && onDeleteSaved != null)
                        LibraryItemMenu(
                          name: g.name,
                          onRename: (name) => onRenameSaved!(g, name),
                          onDelete: () => onDeleteSaved!(g),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

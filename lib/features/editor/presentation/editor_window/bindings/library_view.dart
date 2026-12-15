import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/library_graphic_validator.dart';
import '../../../../library/presentation/library_manager/library_manager.dart';
import '../../../../library/presentation/library_manager/widgets/library_catalog_grid.dart';
import '../../../../library/presentation/library_manager/widgets/library_templates_list.dart';
import '../widgets/editor_library_sidebar.dart';
import '../editor_session.dart';
import 'media_import_actions.dart';
import 'studio_actions.dart';

/// Window-local navigation and filtering. The library Cubit owns stored items.
final class LibraryView {
  LibraryView(this._window, this._media, this._studio);
  final EditorSession _window;
  final MediaImportActions _media;
  final StudioActions _studio;
  int libraryTab = 0;
  String filter = '';

  Widget build() => EditorLibrarySidebar(
    tab: libraryTab,
    onManage: _manageLibrary,
    onSearch: (query) {
      final value = query.toLowerCase();
      _window.updateView(() => filter = value);
      if (libraryTab == 1) {
        unawaited(_window.libraryCubit.searchGraphics(value));
      }
    },
    onSelectTab: (tab) {
      _window.updateView(() => libraryTab = tab);
      if (tab == 1) {
        unawaited(_window.libraryCubit.searchGraphics(filter));
      }
    },
    onImportImage: () => _window.guarded(_media.importImage),
    onImportSvg: () => _window.guarded(_media.importSvg),
    content: switch (libraryTab) {
      2 => EditorLibraryTextTab(
        onAdd: () => _window.guarded(() => _media.textEditor()),
      ),
      3 => LibraryTemplatesList(
        filter: filter,
        templates: _window.templates,
        onAddBuiltIn: (name) =>
            _window.guarded(() => _studio.addTemplate(name)),
        onAddSaved: (template) => _window.editor.addScene(template: template),
        onRenameSaved: (template, name) => _window.guarded(
          () => _window.libraryCubit.renameTemplate(template.id, name),
        ),
        onDeleteSaved: (template) => _window.guarded(
          () => _window.libraryCubit.removeTemplate(template.id),
        ),
      ),
      _ => LibraryCatalogGrid(
        catalog: _window.catalog,
        graphics: _window.userLibrary,
        tab: libraryTab,
        filter: filter,
        hasMore: _window.libraryCubit.state.hasMoreGraphics,
        onAddBuiltIn: (item) => _window.guarded(() => _media.addAsset(item)),
        onAddSaved: (graphic) =>
            _window.editor.add(graphic.copyWith(id: newId())),
        onRenameSaved: (graphic, name) => _window.guarded(
          () => _window.libraryCubit.renameGraphic(graphic.id, name),
        ),
        onDeleteSaved: (graphic) => _window.guarded(
          () => _window.libraryCubit.removeGraphic(graphic.id),
        ),
        onLoadMore: _window.libraryCubit.loadMoreGraphics,
      ),
    },
  );

  Future<void> _manageLibrary() async {
    await showDialog<void>(
      context: _window.context,
      builder: (_) => LibraryManager(
        library: _window.libraryCubit,
        onImport: _media.importLibrarySvgs,
        validator: LibraryGraphicValidator(_window.art),
      ),
    );
    if (_window.mounted) {
      await _window.libraryCubit.searchGraphics(libraryTab == 1 ? filter : '');
    }
  }
}

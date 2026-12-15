import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/di/font_sources.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import '../../domain/contracts/font_download_repository.dart';
import 'font_download_cubit.dart';

class DownloadFontsDialog extends StatelessWidget {
  const DownloadFontsDialog({super.key, this.repository});
  final FontDownloadRepository? repository;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        FontDownloadCubit(repository ?? createFontDownloads())..load(),
    child: BlocBuilder<FontDownloadCubit, FontDownloadState>(
      builder: (context, state) => AppDialog.alert(
        title: AppText(context.l10n.downloadArabicFonts),
        content: SizedBox(
          width: 520,
          height: 420,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppText(
                context
                    .l10n
                    .fontsSupportArabicEnglishDownloadOnceThenUseOfflineSelectedFontEmbedded,
              ),
              const SizedBox(height: 12),
              if (state.loading) const AppLinearProgressIndicator(),
              if (state.error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppText(
                    context.localizeMessage(state.error!),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Expanded(
                child: ListView(
                  children: [
                    for (final font in state.fonts)
                      ListTile(
                        title: AppText(font.name),
                        subtitle: AppText(
                          state.saved.contains(font.id)
                              ? context.l10n.downloadedArabicEnglish
                              : context.l10n.arabicEnglishGoogleFonts,
                        ),
                        trailing: state.busy == font.id
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: AppProgressIndicator(strokeWidth: 2),
                              )
                            : Icon(
                                state.saved.contains(font.id)
                                    ? Icons.check_circle_outline
                                    : Icons.download_outlined,
                              ),
                        enabled: state.busy == null,
                        onTap: () async {
                          final bytes = await context
                              .read<FontDownloadCubit>()
                              .obtain(font);
                          if (context.mounted && bytes != null) {
                            Navigator.pop<(String, Uint8List)>(context, (
                              font.name,
                              bytes,
                            ));
                          }
                        },
                      ),
                  ],
                ),
              ),
              if (!state.loading && state.fonts.isEmpty)
                AppButton.text(
                  onPressed: () => context.read<FontDownloadCubit>().load(),
                  child: AppText(context.l10n.retry),
                ),
            ],
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.pop(context),
            child: AppText(context.l10n.cancel),
          ),
        ],
      ),
    ),
  );
}

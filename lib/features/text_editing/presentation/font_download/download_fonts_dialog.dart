import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'font_download_cubit.dart';
import '../../data/downloadable_fonts.dart';
import '../../../../l10n/app_strings.dart';

class DownloadFontsDialog extends StatelessWidget {
  const DownloadFontsDialog({super.key, this.repository});
  final DownloadableFonts? repository;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => FontDownloadCubit(repository ?? DownloadableFonts())..load(),
    child: BlocBuilder<FontDownloadCubit, FontDownloadState>(
      builder: (context, state) => AlertDialog(
        title: const LText(AppString.downloadArabicFonts),
        content: SizedBox(
          width: 520,
          height: 420,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const LText(
                AppString
                    .fontsSupportArabicEnglishDownloadOnceThenUseOfflineSelectedFontEmbedded,
              ),
              const SizedBox(height: 12),
              if (state.loading) const LinearProgressIndicator(),
              if (state.error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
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
                        title: Text(font.name),
                        subtitle: LText(
                          state.saved.contains(font.id)
                              ? AppString.downloadedArabicEnglish
                              : AppString.arabicEnglishGoogleFonts,
                        ),
                        trailing: state.busy == font.id
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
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
                TextButton(
                  onPressed: () => context.read<FontDownloadCubit>().load(),
                  child: const LText(AppString.retry),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const LText(AppString.cancel),
          ),
        ],
      ),
    ),
  );
}

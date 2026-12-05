import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../domain/app_info_snapshot.dart';
import '../navigation/app_info_navigation.dart';
import '../release_history/release_history_page.dart';
import '../widgets/app_info_layout.dart';
import 'app_info_page.dart';
import 'widgets/app_info_load_status.dart';

/// One finite read per opening/retry; FutureBuilder owns subscription identity.
class AppInfoScreen extends StatefulWidget {
  const AppInfoScreen({
    super.key,
    required this.load,
    required this.destination,
  });
  final Future<AppInfoSnapshot> Function() load;
  final AppInfoDestination destination;

  @override
  State<AppInfoScreen> createState() => _AppInfoScreenState();
}

class _AppInfoScreenState extends State<AppInfoScreen> {
  late Future<AppInfoSnapshot> _future;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _future = _startLoad();
  }

  Future<AppInfoSnapshot> _startLoad() {
    _loading = true;
    final future = Future<AppInfoSnapshot>.sync(widget.load).whenComplete(() {
      _loading = false;
    });
    // Observe errors immediately, including a retry that fails before the next
    // frame or a result arriving after this view has been disposed.
    future.ignore();
    return future;
  }

  void _retry() {
    if (!mounted || _loading) return;
    final next = _startLoad();
    setState(() {
      _future = next;
    });
  }

  String _title(BuildContext context) => switch (widget.destination) {
    AppInfoDestination.about => context.l10n.aboutMbsketch,
    AppInfoDestination.history => context.l10n.whatSNew,
  };

  @override
  Widget build(BuildContext context) => FutureBuilder<AppInfoSnapshot>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done &&
          snapshot.hasData) {
        return switch (widget.destination) {
          AppInfoDestination.about => AppInfoPage(info: snapshot.requireData),
          AppInfoDestination.history => ReleaseHistoryPage(
            info: snapshot.requireData,
          ),
        };
      }
      return AppInfoLayout(
        title: _title(context),
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: AppInfoLoadStatus(
              failed:
                  snapshot.connectionState == ConnectionState.done &&
                  snapshot.hasError,
              onRetry: _retry,
            ),
          ),
        ],
      );
    },
  );
}

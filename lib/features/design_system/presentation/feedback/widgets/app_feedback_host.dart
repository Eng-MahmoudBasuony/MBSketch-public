import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../app_feedback_cubit.dart';
import 'app_feedback_card.dart';

class AppFeedbackHost extends StatefulWidget {
  const AppFeedbackHost({super.key, required this.cubit});
  final AppFeedbackCubit cubit;
  @override
  State<AppFeedbackHost> createState() => _FeedbackHostState();
}

class _FeedbackHostState extends State<AppFeedbackHost> {
  @override
  void dispose() {
    widget.cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<AppFeedbackCubit, List<FeedbackNotice>>(
        bloc: widget.cubit,
        builder: (context, notices) => notices.isEmpty
            ? const SizedBox.shrink()
            : Positioned(
                top: MediaQuery.paddingOf(context).top + 72,
                left: 16,
                right: 16,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 440,
                      maxHeight: MediaQuery.sizeOf(context).height * .4,
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final notice in notices)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: AppFeedbackCard(
                                key: ValueKey(notice.id),
                                notice: notice,
                                cubit: widget.cubit,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      );
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/json.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models.dart';
import '../../auth/application/auth_controller.dart';
import '../../payments/pay_flow.dart';
import '../../video/video_room_screen.dart';
import '../application/devotee_providers.dart';
import '../data/devotee_repository.dart';

/// Vedic classes: browse, enrol (free or Razorpay), join
/// (`pages/dashboards/devotee/components/ClassesTab.js`).
class ClassesScreen extends ConsumerWidget {
  const ClassesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('classes.title', 'Vedic Classes')),
          bottom: TabBar(
            tabs: [
              Tab(text: context.tr('classes.browse', 'Browse')),
              Tab(text: context.tr('classes.myClasses', 'My Classes')),
            ],
          ),
        ),
        body: const TabBarView(children: [_BrowseTab(), _MyClassesTab()]),
      ),
    );
  }
}

class _BrowseTab extends ConsumerWidget {
  const _BrowseTab();

  Future<void> _enroll(
    BuildContext context,
    WidgetRef ref,
    VedicClass c,
  ) async {
    final repo = ref.read(devoteeRepositoryProvider);
    try {
      final intent = await repo.enroll(c.id);
      if (!context.mounted) return;
      final ok = await payAndConfirm(
        context,
        ref,
        intent: intent,
        description: c.title,
        confirm: (r) => repo.confirmEnrollment(c.id, r.paymentId),
      );
      if (ok && context.mounted) {
        showSnack(context, 'Enrolled in ${c.title}');
      }
      ref
        ..invalidate(classesProvider)
        ..invalidate(myEnrollmentsProvider);
    } catch (e) {
      if (context.mounted) {
        showSnack(context, ApiException.messageOf(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(classesProvider);
    return AsyncView(
      value: value,
      onRetry: () => ref.invalidate(classesProvider),
      data: (list) => list.isEmpty
          ? const EmptyState(
              icon: Icons.school_outlined,
              message: 'No classes scheduled yet.',
            )
          : RefreshableList(
              onRefresh: () => ref.refresh(classesProvider.future),
              padding: const EdgeInsets.all(16),
              children: [
                for (final c in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    c.title,
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                ),
                                Text(
                                  c.isFree
                                      ? context.tr('classes.free', 'Free')
                                      : rupees(c.price),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.saffronDark,
                                  ),
                                ),
                              ],
                            ),
                            Text('${c.priestName} · ${c.category}'),
                            if (c.description.isNotEmpty)
                              Text(
                                c.description,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            const SizedBox(height: 4),
                            Text(
                              '${dateTime(c.scheduleTime)} · '
                              '${c.durationMinutes} min · '
                              '${c.availableSlots} seats left',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: FilledButton(
                                onPressed: c.availableSlots <= 0
                                    ? null
                                    : () => _enroll(context, ref, c),
                                child: Text(
                                  context.tr('classes.enroll', 'Enroll'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _MyClassesTab extends ConsumerWidget {
  const _MyClassesTab();

  Future<void> _join(BuildContext context, WidgetRef ref, Json e) async {
    final link = str(e['meeting_link']);
    final isFree = boolean(e['is_free']);
    // Free classes use an external meeting link (as on the web).
    if (isFree || str(e['room_id']).isEmpty) {
      if (link.isNotEmpty) {
        await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
      } else if (context.mounted) {
        showSnack(context, 'The class room has not opened yet.');
      }
      return;
    }
    try {
      final t = await ref
          .read(devoteeRepositoryProvider)
          .classJoinToken(str(e['class_id']));
      if (!context.mounted) return;
      await context.push(
        '/video',
        extra: VideoRoomArgs(
          authToken: str(t['token']),
          userName: ref.read(authControllerProvider).value?.name ?? 'Student',
          title: str(e['class_title'], 'Class'),
        ),
      );
    } on ApiException catch (err) {
      if (!context.mounted) return;
      if (err.isNotFound && link.isNotEmpty) {
        await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
      } else {
        showSnack(
          context,
          err.isNotFound
              ? 'In-app class video is not available yet.'
              : err.message,
          error: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(myEnrollmentsProvider);
    return AsyncView(
      value: value,
      onRetry: () => ref.invalidate(myEnrollmentsProvider),
      data: (list) => list.isEmpty
          ? const EmptyState(
              icon: Icons.school_outlined,
              message: 'You have not enrolled in any classes yet.',
            )
          : RefreshableList(
              onRefresh: () => ref.refresh(myEnrollmentsProvider.future),
              padding: const EdgeInsets.all(16),
              children: [
                for (final e in list)
                  Card(
                    child: ListTile(
                      title: Text(str(e['class_title'])),
                      subtitle: Text(
                        '${str(e['priest_name'])}\n'
                        '${dateTime(date(e['schedule_time']))}',
                      ),
                      isThreeLine: true,
                      trailing: FilledButton(
                        onPressed: () => _join(context, ref, e),
                        child: const Text('Join'),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

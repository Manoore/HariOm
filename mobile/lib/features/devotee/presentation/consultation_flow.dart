import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/json.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models.dart';
import '../../astrologer/data/astrologer_repository.dart';
import '../../auth/application/auth_controller.dart';
import '../../video/video_room_screen.dart';
import '../application/devotee_providers.dart';

/// Starts a paid video consultation (per-minute wallet billing), as in
/// `components/VideoConsultation/VideoConsultation.js`:
/// `POST /api/consultation/start` → join 100ms with `user_token` →
/// `POST .../process-minute` every 60 s → `POST .../end`.
Future<void> startConsultation(
  BuildContext context,
  WidgetRef ref,
  Astrologer astrologer,
) async {
  final ok = await confirmDialog(
    context,
    title: 'Call ${astrologer.name}?',
    message: '${rupees(astrologer.ratePerMinute)} per minute will be charged '
        'from your wallet (free minutes are used first).',
    confirmLabel: 'Start call',
  );
  if (!ok || !context.mounted) return;

  final repo = ref.read(astrologerRepositoryProvider);
  ConsultationSession? session;
  final started = await runWithFeedback(context, () async {
    session = await repo.startConsultation(astrologer.userId);
  });
  if (!started || session == null || !context.mounted) return;

  final s = session!;
  final userName = ref.read(authControllerProvider).value?.name ?? 'Devotee';
  await context.push(
    '/video',
    extra: VideoRoomArgs(
      authToken: s.userToken,
      userName: userName,
      title: astrologer.name,
      tickEvery: const Duration(seconds: 60),
      onTick: () async {
        try {
          final r = await repo.processMinute(s.callId);
          switch (str(r['status'])) {
            case 'insufficient_balance':
              return 'Wallet balance exhausted. Ending call.';
            case 'call_not_active':
              return 'The call has ended.';
            default:
              return null;
          }
        } catch (_) {
          return null; // transient network error: keep the call going
        }
      },
      onLeave: (reason) async {
        await repo.endConsultation(s.callId, reason);
      },
    ),
  );
  ref.invalidate(walletProvider);
}

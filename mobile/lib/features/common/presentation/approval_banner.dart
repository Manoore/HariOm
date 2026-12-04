import 'package:flutter/material.dart';

import '../../../core/api/json.dart';

/// Tells a priest / shop owner whether an admin has approved their profile.
/// Hidden once approved; until then devotees can't find them.
class ApprovalBanner extends StatelessWidget {
  const ApprovalBanner({super.key, required this.profile, required this.what});

  /// The provider's own profile (`approval_status`, `rejection_reason`).
  final Json profile;

  /// What devotees can't see yet, e.g. "your profile" or "your shop".
  final String what;

  @override
  Widget build(BuildContext context) {
    final status = str(profile['approval_status'], 'approved');
    if (status == 'approved') return const SizedBox.shrink();
    final rejected = status == 'rejected';
    final reason = str(profile['rejection_reason']);
    final color = rejected ? Colors.red.shade700 : Colors.orange.shade800;
    return Container(
      key: const Key('approval_banner'),
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            rejected ? Icons.error_outline : Icons.hourglass_top,
            color: color,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rejected ? 'Not approved yet' : 'Waiting for admin approval',
                  style: TextStyle(fontWeight: FontWeight.w700, color: color),
                ),
                const SizedBox(height: 2),
                Text(
                  rejected
                      ? '${reason.isEmpty ? 'An admin asked for changes.' : reason} '
                            'Update $what and it will be reviewed again.'
                      : "Devotees can't see $what until an admin approves it. "
                            "We'll notify you.",
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

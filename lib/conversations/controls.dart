import 'package:flutter/material.dart';

import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../widgets/common/inline_status.dart';
import 'state.dart';

class PilotStatus extends StatelessWidget {
  const PilotStatus({super.key, this.error, this.retry});
  final Object? error;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InlineStatus(
            error == null
                ? context.tr('المحادثة مش متاحة حاليًا.')
                : chatError(error!),
            error: error != null,
            icon: Icons.speaker_notes_off_outlined,
          ),
          if (retry != null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: retry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(context.tr('إعادة المحاولة')),
            ),
          ],
        ],
      ),
    ),
  );
}

Future<bool> confirmConversationAction(
  BuildContext context,
  String title,
  String description,
  String action, {
  IconData icon = Icons.mark_email_unread_outlined,
  bool destructive = false,
}) async {
  final colors = Theme.of(context).colorScheme;
  return await showPageDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          insetPadding: const EdgeInsets.all(16),
          scrollable: true,
          icon: Icon(
            icon,
            color: destructive ? colors.error : colors.primary,
            size: 32,
          ),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
          ),
          content: Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 16,
              height: 1.65,
            ),
          ),
          actionsOverflowButtonSpacing: 8,
          actions: [
            TextButton(
              onPressed: () => closePage(ctx, false),
              child: Text(tr('رجوع')),
            ),
            FilledButton(
              key: const ValueKey('chat-confirm'),
              style: destructive
                  ? FilledButton.styleFrom(
                      backgroundColor: colors.error,
                      foregroundColor: colors.onError,
                    )
                  : null,
              onPressed: () => closePage(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
}

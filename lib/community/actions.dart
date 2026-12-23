import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../l10n/catalog.dart';
import '../navigation/page_actions.dart';
import '../styles/brand.dart';
import 'state.dart';

Future<void> tryAction(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
    if (context.mounted && success != null) notice(context, success);
  } catch (e) {
    if (context.mounted) notice(context, errorText(e));
  }
}

Future<void> changeBlock(
  BuildContext context,
  WidgetRef ref,
  Member user, {
  bool block = true,
}) async {
  final yes = await showPageDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(block ? tr('حظر {0}؟', [user.name]) : tr('إلغاء الحظر؟')),
      content: Text(
        block
            ? tr('مش هتشوفوا مشاركات بعض. تقدر ترجع عن الحظر من «شخصيتي».')
            : tr('هتشوف مشاركات {0} من جديد.', [user.name]),
      ),
      actions: [
        TextButton(
          onPressed: () => closePage<bool>(ctx, false),
          child: Text(tr('إلغاء')),
        ),
        FilledButton(
          onPressed: () => closePage<bool>(ctx, true),
          child: Text(block ? tr('تأكيد الحظر') : tr('إلغاء الحظر')),
        ),
      ],
    ),
  );
  if (context.mounted && yes == true) {
    await tryAction(
      context,
      () => ref.read(communityProvider.notifier).block(user.id, block),
      success: block ? tr('تم الحظر.') : tr('تم إلغاء الحظر.'),
    );
  }
}

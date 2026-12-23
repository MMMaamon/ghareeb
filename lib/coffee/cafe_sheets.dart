import 'package:flutter/material.dart';

import '../data/models.dart';
import '../l10n/catalog.dart';
import '../navigation/page_actions.dart';
import 'cafe_lobby.dart';
import 'cafe_session.dart';

Future<int?> pickCafeTable(BuildContext context, CafeState session) =>
    showPageSheet<int>(
      context: context,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 580),
      builder: (sheet) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('اختار ترابيزة'),
                      style: Theme.of(sheet).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    onPressed: () => closePage(sheet),
                    tooltip: tr('إغلاق'),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Text(
                tr('كل ترابيزة هتفتكر مكانك ومسوداتك لحد ما تخرج من القهوة.'),
              ),
              const SizedBox(height: 16),
              CafeTableChoices(
                selected: session.tableIndex,
                select: (i) => closePage(sheet, i),
                progress: session.answered,
              ),
            ],
          ),
        ),
      ),
    );

Future<bool> confirmCafeExit(BuildContext context) async =>
    await showPageDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(tr('تخرج من القهوة؟')),
        content: Text(
          tr(
            'هنمسح كلامك ومسوداتك وتفاعلاتك وبلاغاتك في كل الترابيزات. الحظر هيفضل ساري.',
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('coffee-stay'),
            onPressed: () => closePage(dialog, false),
            child: Text(tr('أكمّل القعدة')),
          ),
          FilledButton(
            key: const ValueKey('coffee-confirm-leave'),
            onPressed: () => closePage(dialog, true),
            child: Text(tr('خروج ومسح')),
          ),
        ],
      ),
    ) ??
    false;

enum CafeSafety { report, block }

Future<CafeSafety?> cafeSafetyMenu(
  BuildContext context,
  Member member, {
  required bool canReport,
}) => showPageSheet<CafeSafety>(
  context: context,
  showDragHandle: true,
  constraints: const BoxConstraints(maxWidth: 460),
  builder: (sheet) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Text(
              member.name,
              style: Theme.of(sheet).textTheme.titleMedium,
            ),
          ),
          if (canReport)
            ListTile(
              key: ValueKey('coffee-report-${member.id}'),
              leading: const Icon(Icons.flag_outlined),
              title: Text(tr('إبلاغ محلي وإخفاء')),
              subtitle: Text(tr('للمشاركة دي بس، لحد نهاية القعدة')),
              onTap: () => closePage(sheet, CafeSafety.report),
            ),
          ListTile(
            key: ValueKey('coffee-block-${member.id}'),
            leading: const Icon(Icons.block_rounded),
            title: Text(tr('حظر الشخصية')),
            subtitle: Text(tr('في القهوة والساحة كمان')),
            onTap: () => closePage(sheet, CafeSafety.block),
          ),
        ],
      ),
    ),
  ),
);

Future<String?> cafeReportReason(
  BuildContext context,
) => showPageDialog<String>(
  context: context,
  builder: (dialog) => SimpleDialog(
    title: Text(tr('إبلاغ محلي وإخفاء')),
    children: [
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Text(
          tr(
            'البلاغ مؤقت ومش هيتبعت لحد. هنخفي المشاركة وردّك عليها لحد ما تخرج.',
          ),
        ),
      ),
      for (final reason in [tr('إساءة'), tr('معلومات شخصية'), tr('إزعاج')])
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          onTap: () => closePage(dialog, reason),
          title: Text(reason),
        ),
      TextButton(onPressed: () => closePage(dialog), child: Text(tr('إلغاء'))),
    ],
  ),
);

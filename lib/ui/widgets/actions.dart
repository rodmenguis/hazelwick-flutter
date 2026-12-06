import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import 'common.dart';

void showMessage(BuildContext context, String message) {
  final m = ScaffoldMessenger.maybeOf(context);
  m?.hideCurrentSnackBar();
  m?.showSnackBar(SnackBar(content: Text(message)));
}

/// Claim a special, then open its code sheet. Errors become a friendly snackbar.
Future<void> claimSpecialFlow(BuildContext context, WidgetRef ref, Special special) async {
  try {
    final code = await ref.read(repositoryProvider).claimSpecial(special.id);
    ref.read(refreshTickProvider.notifier).bump();
    if (context.mounted) await showCodeSheet(context, code: code.code, label: special.title);
  } on AppException catch (e) {
    ref.read(refreshTickProvider.notifier).bump();
    if (context.mounted) showMessage(context, e.message);
  }
}

/// Reopen the code sheet for a special this member already claimed.
Future<void> viewSpecialCodeFlow(BuildContext context, WidgetRef ref, Special special) async {
  try {
    final codes = await ref.read(repositoryProvider).getCodes();
    final mine = codes.where((c) => c.specialId == special.id).toList();
    if (mine.isEmpty) throw AppException.token('NOT_FOUND');
    if (context.mounted) await showCodeSheet(context, code: mine.first.code, label: special.title);
  } on AppException catch (e) {
    if (context.mounted) showMessage(context, e.message);
  }
}

/// Label shown on the code sheet: the special title for special codes, otherwise the type label.
Future<String> labelForCode(WidgetRef ref, Code code) async {
  if (code.kind == CodeKind.special && code.specialId != null) {
    try {
      final d = await ref.read(repositoryProvider).getSpecial(code.specialId!);
      return d.special.title;
    } on AppException {
      return codeKindLabel(code.kind);
    }
  }
  return codeKindLabel(code.kind);
}

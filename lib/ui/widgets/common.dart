import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';
import 'demo_settings_sheet.dart';

/// Page padding used by every screen.
const kPagePad = EdgeInsets.symmetric(horizontal: 20);

/// Renders an AsyncValue with a quiet spinner and a retry-able error line.
Widget asyncBody<T>(AsyncValue<T> v, Widget Function(T data) data, {VoidCallback? onRetry}) {
  return v.when(
    skipLoadingOnReload: true,
    data: data,
    loading: () => const Padding(
      padding: EdgeInsets.all(32),
      child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))),
    ),
    error: (e, _) => Padding(
      padding: const EdgeInsets.all(16),
      child: Notice.error(e is AppException ? e.message : 'Something went wrong. Pull down to try again.'),
    ),
  );
}

enum NoticeKind { error, success, info }

/// Inline notice (errors from SPEC 4.8, success confirmations).
class Notice extends StatelessWidget {
  const Notice(this.message, {super.key, this.kind = NoticeKind.info});
  const Notice.error(this.message, {super.key}) : kind = NoticeKind.error;
  const Notice.success(this.message, {super.key}) : kind = NoticeKind.success;

  final String message;
  final NoticeKind kind;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (kind) {
      NoticeKind.error => (Brand.dangerSoft, Brand.danger, Icons.error_outline_rounded),
      NoticeKind.success => (Brand.sageSoft, Brand.sage, Icons.check_circle_outline_rounded),
      NoticeKind.info => (Brand.surfaceAlt, Brand.inkMuted, Icons.info_outline_rounded),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(Brand.rControl)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: fg, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: Type.body(color: kind == NoticeKind.success ? Brand.ink : fg, w: FontWeight.w600, size: 15)),
            ),
          ],
        ),
      ),
    );
  }
}

/// White rounded card with the brand shadow.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color = Brand.surface, this.border});
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(Brand.rCard);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: Brand.shadow),
      child: Material(
        color: color,
        shape: border == null
            ? RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: Brand.line.withValues(alpha: 0.6)))
            : RoundedRectangleBorder(borderRadius: radius),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 12),
        child: Row(
          children: [
            Expanded(child: Semantics(header: true, child: Text(text, style: Type.section()))),
            ?trailing,
          ],
        ),
      );
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.bg = Brand.accentSoft, this.fg = Brand.primary, this.icon});
  final String text;
  final Color bg;
  final Color fg;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(Brand.rPill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 4)],
          Text(text, style: Type.caption(color: fg, w: FontWeight.w700)),
        ]),
      );
}

/// Round icon button that opens the demo settings sheet (Use server, Reset demo, Sign out).
class SettingsButton extends ConsumerWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
        tooltip: 'Demo settings',
        icon: const Icon(Icons.tune_rounded),
        onPressed: () => showDemoSettings(context),
      );
}

/// Bottom sheet showing a one-time code in large type with a QR (SPEC M4).
Future<void> showCodeSheet(BuildContext context, {required String code, required String label}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => CodeSheet(code: code, label: label),
  );
}

class CodeSheet extends StatelessWidget {
  const CodeSheet({super.key, required this.code, required this.label});
  final String code;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Pill(label, icon: Icons.local_cafe_outlined),
          const SizedBox(height: 16),
          Semantics(
            label: 'Your code is $code',
            child: ExcludeSemantics(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(code, key: const Key('code-sheet-code'), style: Type.code()),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(Brand.rCard),
              border: Border.all(color: Brand.line, width: 2),
            ),
            child: Semantics(
              label: 'QR code for $code',
              child: QrImageView(
                data: code,
                size: 176,
                padding: EdgeInsets.zero,
                eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Brand.ink),
                dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Brand.ink),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Show this to the till.', style: Type.title()),
          const SizedBox(height: 4),
          Text('Your code stays in Your codes until it is used.', textAlign: TextAlign.center, style: Type.caption()),
          const SizedBox(height: 20),
          OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
        ],
      ),
    );
  }
}

/// Shows the app back arrow only when there is somewhere to go back to.
Widget? backButton(BuildContext context, {String fallback = '/'}) {
  return IconButton(
    tooltip: 'Back',
    icon: const Icon(Icons.arrow_back_rounded),
    onPressed: () => context.canPop() ? context.pop() : context.go(fallback),
  );
}

/// Formats "7 of 12".
String ofCard(int n, int per) => '$n of $per';

/// Row for a one-time code in "Your codes".
class CodeRow extends StatelessWidget {
  const CodeRow({super.key, required this.code, required this.now, required this.onShow});
  final Code code;
  final DateTime now;
  final VoidCallback onShow;

  @override
  Widget build(BuildContext context) {
    final used = code.redeemed;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(code.code, style: Type.code(size: 17, color: used ? Brand.inkMuted : Brand.ink)),
                const SizedBox(height: 4),
                Row(children: [
                  Text(codeKindLabel(code.kind), style: Type.caption()),
                  const SizedBox(width: 8),
                  if (used) const Pill('Used', bg: Brand.sageSoft, fg: Brand.sage),
                ]),
                const SizedBox(height: 2),
                Text(relativeTime(code.createdAt, now), style: Type.caption(w: FontWeight.w400)),
              ],
            ),
          ),
          TextButton(onPressed: onShow, child: const Text('Show')),
        ],
      ),
    );
  }
}

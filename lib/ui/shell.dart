import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/providers.dart';
import 'theme/naghm_theme.dart';

// إحداثيات الشريط العائم: الدوك ملزوق بالأرض والميني بلاير فوقه
// بgap رفيع — نفس مقاسات التصميم (dock p-1 + item py-1.5 = 56).
const double kDockSideMargin = 20;
const double kDockBottomMargin = 10;
const double kDockHeight = 56;
const double kMiniGap = 4;

/// هيدر الوجهة المشترك من التصميم (Shared Destination Header):
/// عنوان ضخم بخط العرض + سطر mono ملوّن بالإحصائيات +
/// زر تبديل اللغة + زرار إجراءات بالتدرّج البنفسجي→السماوي.
class ShellHeader extends ConsumerWidget {
  const ShellHeader({
    super.key,
    required this.title,
    required this.stats,
    required this.statsColor,
    this.onAction,
    this.actionIcon = Icons.add_rounded,
  });

  final String title;
  final String stats;
  final Color statsColor;
  final VoidCallback? onAction;
  final IconData actionIcon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final scheme = Theme.of(context).colorScheme;
    final palette = Theme.of(context).extension<NaghmPalette>()!;
    // الزر بيوضّح الكود اللي هتتقلب ليه: شاشة عربي → EN، شاشة إنجليزي → AR.
    final target = lang == AppLang.ar ? 'EN' : 'AR';
    // المونو سبانش بيدّي tracking للاتيني بس؛ العربي متصل ومبوّن.
    final statsStyle = NaghmText.monoMd.copyWith(
      color: statsColor,
      letterSpacing: lang == AppLang.ar ? 0 : NaghmText.monoMd.letterSpacing,
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(
        NaghmSpacing.pageMargin,
        14,
        NaghmSpacing.pageMargin,
        8,
      ),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: NaghmText.headlineLgMobile.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  stats,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: statsStyle,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(NaghmRadii.pill),
              onTap: () => ref.read(langProvider.notifier).toggle(),
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(NaghmRadii.pill),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.7),
                  ),
                ),
                child: Text(
                  target,
                  style: NaghmText.monoMd.copyWith(
                    color: scheme.onSurfaceVariant,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ),
          ),
          if (onAction != null) ...[
            const SizedBox(width: 6),
            Material(
              color: Colors.transparent,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onAction,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: palette.action,
                    boxShadow: [
                      BoxShadow(
                        color: NaghmColors.violetDeep.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(actionIcon, size: 20, color: Colors.white),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

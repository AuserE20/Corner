import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../models/media_item.dart';
import '../services/importer.dart' show ImportResult;
import '../state/providers.dart';
import 'artwork.dart';
import 'glass.dart';
import 'legal_page.dart';
import 'now_playing.dart';
import 'shell.dart';
import 'theme/naghm_theme.dart';

sealed class _Row {}

class _HeaderRow extends _Row {
  _HeaderRow(this.title, this.count);
  final String title;
  final int count;
}

class _TrackRow extends _Row {
  _TrackRow(this.item, this.queueIndex);
  final MediaItem item;
  final int queueIndex;
}

class LibraryPage extends ConsumerWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sections = ref.watch(sectionsProvider);
    final sort = ref.watch(sortModeProvider);
    final kindTab = ref.watch(kindFilterProvider);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final s = ref.watch(stringsProvider);
    final hasCurrent =
        ref.watch(currentItemProvider.select((v) => v.value != null));

    return Rtl(child: Scaffold(
      body: GlassBackground(
        child: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Column(
                children: [
                  const _Header(),
                  Expanded(
                    child: _TabSwitcher(
                      index: switch (kindTab) {
                        KindFilter.settings => 0,
                        KindFilter.favorites => 1,
                        KindFilter.video => 2,
                        _ => 3,
                      },
                      child: _withFilterBar(
                        kindTab,
                        kindTab == KindFilter.settings
                            ? const _SettingsBody()
                            : kindTab == KindFilter.favorites
                                ? const _FavoritesBody()
                                : sort == SortMode.folder
                                    ? const _FolderBody(path: '')
                                    : sections.when(
                                                loading: () => const Center(
                                                    child:
                                                        CircularProgressIndicator()),
                                                error: (e, _) => Center(
                                                    child: Text(
                                                        '${s.t('حصل خطأ', 'Error')}: $e')),
                                                data: (data) =>
                                                    _SectionList(sections: data),
                                              ),
                      ),
                    ),
                  ),
                ],
              ),
              if (!keyboardOpen) ...[
                const _BottomFade(height: 230),
                if (hasCurrent)
                  Positioned(
                    left: kDockSideMargin,
                    right: kDockSideMargin,
                    bottom: MediaQuery.paddingOf(context).bottom +
                        kDockBottomMargin +
                        kDockHeight +
                        kMiniGap,
                    child: const MiniPlayer(),
                  ),
                Positioned(
                  left: kDockSideMargin,
                  right: kDockSideMargin,
                  bottom:
                      MediaQuery.paddingOf(context).bottom + kDockBottomMargin,
                  child: const _NavBar(),
                ),
              ],
            ],
          ),
        ),
      ),
    ));
  }
}

/// بيقلّب بين صفحات التابات بانزلاق + fade، واتجاه الانزلاق حسب ترتيب التاب (واتجاه اللغة).
class _TabSwitcher extends StatefulWidget {
  const _TabSwitcher({required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  State<_TabSwitcher> createState() => _TabSwitcherState();
}

class _TabSwitcherState extends State<_TabSwitcher> {
  int _prev = 0;

  @override
  void didUpdateWidget(_TabSwitcher old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _prev = old.index;
  }

  @override
  Widget build(BuildContext context) {
    // التابات ثابتة على الشاشة (الشمال 0..2 واليمين 3..5) فالاتجاه دايماً أفقي ثابت.
    final forward = widget.index >= _prev;
    final dir = forward ? 1.0 : -1.0;
    final current = ValueKey<int>(widget.index);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 360),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) {
        final incoming = child.key == current;
        final slide = Tween<Offset>(
          begin: Offset(incoming ? dir * 0.35 : -dir * 0.35, 0),
          end: Offset.zero,
        ).animate(anim);
        return FadeTransition(
          opacity: anim,
          child: SlideTransition(position: slide, child: child),
        );
      },
      child: KeyedSubtree(
        key: current,
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}

/// تدرّج أسود تحت القايمة عشان الصفوف تختفي بنعومة قبل الشريط العايم.
class _BottomFade extends StatelessWidget {
  const _BottomFade({required this.height});
  final double height;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: height,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                context.bg.withValues(alpha: 0),
                context.bg.withValues(alpha: 0.88),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// دوك التنقل السفلي من التصميم (Primary navigation): أربع وجهات
/// مباشرة — المكتبة · الفيديو · المفضلة · الإعدادات — والعنصر النشط
/// بيأخذ تدرّج بنفسجي→سماوي + أيقونة وليبل زي ما التصميم عايز.
class _NavBar extends ConsumerStatefulWidget {
  const _NavBar();

  @override
  ConsumerState<_NavBar> createState() => _NavBarState();
}

class _NavBarState extends ConsumerState<_NavBar> {
  KindFilter? _pending;
  int _token = 0;

  void _select(KindFilter target) {
    HapticFeedback.selectionClick();
    final my = ++_token;
    setState(() => _pending = target);
    Future.delayed(const Duration(milliseconds: 240), () {
      if (!mounted || my != _token) return;
      ref.read(kindFilterProvider.notifier).set(target);
      setState(() => _pending = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final KindFilter current = ref.watch(kindFilterProvider);
    final KindFilter kind = _pending ?? current;
    final s = ref.watch(stringsProvider);
    final scheme = Theme.of(context).colorScheme;
    final palette = Theme.of(context).extension<NaghmPalette>()!;

    final tabs = <(IconData, String, KindFilter)>[
      (Icons.music_note_rounded, s.t('المكتبة', 'Library'), KindFilter.audio),
      (Icons.videocam_rounded, s.t('الفيديو', 'Videos'), KindFilter.video),
      (Icons.favorite_rounded, s.t('المفضلة', 'Favs'), KindFilter.favorites),
      (
        Icons.settings_rounded,
        s.t('الإعدادات', 'Settings'),
        KindFilter.settings,
      ),
    ];
    // "الكل" و"صوت" بيوضّعوا نفس الوجهة: المكتبة.
    final effective = kind == KindFilter.all ? KindFilter.audio : kind;
    final activeIdx = tabs.indexWhere((t) => t.$3 == effective);

    // ترتيب الوجهات دايماً LTR زي التصميم.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        height: kDockHeight,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(NaghmRadii.xl),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        child: Row(
          children: [
            for (var i = 0; i < tabs.length; i++)
              Expanded(
                child: _DockItem(
                  icon: tabs[i].$1,
                  label: tabs[i].$2,
                  active: i == activeIdx,
                  palette: palette,
                  onTap: () => _select(tabs[i].$3),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// عنصر واحد في الدوك: أيقونة + ليبل، والنشط بيأخذ خلفية التدرّج.
class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final NaghmPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = active ? Colors.white : scheme.onSurfaceVariant;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: NaghmMotion.stateChange,
        curve: NaghmMotion.stateChangeCurve,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(NaghmRadii.lg),
          gradient: active ? palette.action : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: NaghmText.labelSm.copyWith(color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Act {
  sortFolder,
  sortDate,
  sortName,
  kindAll,
  kindAudio,
  kindVideo,
  newFolder,
  customizeFolder,
  importFiles,
  importFolder,
  moveFiles,
  refresh,
}

TextStyle _sectionLabel(BuildContext c) => TextStyle(
  fontSize: 12,
  fontWeight: FontWeight.w700,
  color: c.fg54,
);

/// هيدر الوجهة المشترك (Shared Destination Header من التصميم):
/// العنوان بخط العرض + سطر الإحصائيات mono الملوّن + زر اللغة
/// + زر الإجراءات بالتدرّج البنفسجي→السماوي (يفتح نفس منيو الأدوات:
/// الفرز · فولدر جديد · استيراد · نقل · تحديث).
class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(sortModeProvider);
    final kind = ref.watch(kindFilterProvider);
    final s = ref.watch(stringsProvider);
    final scheme = Theme.of(context).colorScheme;

    final sections = ref.watch(sectionsProvider).value;
    final favs = ref.watch(favoriteItemsProvider).value;
    final allItems = sections?.expand((sec) => sec.items).toList() ?? const [];
    final folders = allItems.map((i) => i.folder).toSet().length;
    final clips = allItems.where((i) => i.isVideo).length;
    final total = allItems.length;
    final favCount = favs?.length ?? 0;
    String pad2(int n) => n.toString().padLeft(2, '0');

    final (title, stats, accent) = switch (kind) {
      KindFilter.settings => (
          s.t('الإعدادات', 'Settings'),
          s.t('نغم · مشغّل محلي', 'NAGHM · OFFLINE DECK'),
          scheme.secondary,
        ),
      KindFilter.favorites => (
          s.t('المفضلة', 'Favorites'),
          s.t('${pad2(favCount)} محفوظ', '${pad2(favCount)} SAVED'),
          scheme.tertiary,
        ),
      KindFilter.video => (
          s.t('الفيديو', 'Videos'),
          s.t('${pad2(clips)} مقطع', '${pad2(clips)} CLIPS'),
          scheme.secondary,
        ),
      _ => (
          s.t('المكتبة', 'Library'),
          s.t(
            '$folders فولدرات · $total ملف',
            '$folders FOLDERS · $total LOCAL',
          ),
          scheme.secondary,
        ),
    };

    void onSelected(_Act a) {
      final lib = ref.read(libraryProvider.notifier);
      switch (a) {
        case _Act.sortFolder:
          ref.read(sortModeProvider.notifier).set(SortMode.folder);
        case _Act.sortDate:
          ref.read(sortModeProvider.notifier).set(SortMode.date);
        case _Act.sortName:
          ref.read(sortModeProvider.notifier).set(SortMode.name);
        case _Act.kindAll:
          ref.read(kindFilterProvider.notifier).set(KindFilter.all);
        case _Act.kindAudio:
          ref.read(kindFilterProvider.notifier).set(KindFilter.audio);
        case _Act.kindVideo:
          ref.read(kindFilterProvider.notifier).set(KindFilter.video);
        case _Act.newFolder:
          _createNewFolderDialog(context, ref, s);
        case _Act.customizeFolder:
          _openFolderCustomizeChooser(context, ref, s);
        case _Act.importFiles:
          _import(context, s, lib.importFiles);
        case _Act.importFolder:
          _import(context, s, lib.importFolder);
        case _Act.moveFiles:
          _openMultiMoveSheet(context, ref, s);
        case _Act.refresh:
          lib.refresh();
      }
    }

    return ShellHeader(
      title: title,
      stats: stats,
      statsColor: accent,
      onAction: () => _showMenu(context, s, sort, kind, onSelected),
    );
  }
}

/// بار الفلاتر من التصميم (Filter & Sort Bar): شرائح مجزّئة
/// (الكل · صوت · فيديو) النشطة بتاخذ تدرّج الإجراءات، + زرار
/// «فولدر جديد» — يظهر فوق محتوى المكتبة بس.
class _FilterBar extends ConsumerWidget {
  const _FilterBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = ref.watch(kindFilterProvider);
    final s = ref.watch(stringsProvider);
    final scheme = Theme.of(context).colorScheme;
    final palette = Theme.of(context).extension<NaghmPalette>()!;

    final chips = <(String, KindFilter)>[
      (s.t('الكل', 'All'), KindFilter.all),
      (s.t('صوت', 'Audio'), KindFilter.audio),
      (s.t('فيديو', 'Video'), KindFilter.video),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NaghmSpacing.pageMargin,
        12,
        NaghmSpacing.pageMargin,
        4,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(NaghmRadii.pill),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (label, target) in chips)
                  _FilterChip(
                    label: label,
                    active: kind == target,
                    palette: palette,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(kindFilterProvider.notifier).set(target);
                    },
                  ),
              ],
            ),
          ),
          const Spacer(),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(NaghmRadii.pill),
              onTap: () => _createNewFolderDialog(context, ref, s),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(NaghmRadii.pill),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.create_new_folder_rounded,
                      size: 18,
                      color: scheme.secondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      s.t('فولدر جديد', 'New folder'),
                      style: NaghmText.monoMd.copyWith(
                        color: scheme.onSurface,
                        letterSpacing: s.ar ? 0 : null,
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

/// شريحة واحدة في بار الفلاتر: النشطة بتاخذ تدرّج الإجراءات ونص أبيض.
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.active,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool active;
  final NaghmPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = active ? Colors.white : scheme.onSurfaceVariant;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: NaghmMotion.stateChange,
        curve: NaghmMotion.stateChangeCurve,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(NaghmRadii.pill),
          gradient: active ? palette.action : null,
        ),
        child: Text(
          label.toUpperCase(),
          style: NaghmText.monoMd.copyWith(color: fg),
        ),
      ),
    );
  }
}

/// محتوى المكتبة بيتوسّع ببار الفلاتر فوقه — باقي الوجهات من غيره.
Widget _withFilterBar(KindFilter kind, Widget body) {
  final isLibrary = kind == KindFilter.all ||
      kind == KindFilter.audio ||
      kind == KindFilter.video;
  if (!isLibrary) return body;
  return Column(
    children: [const _FilterBar(), Expanded(child: body)],
  );
}

class _MenuLabel extends StatelessWidget {
  const _MenuLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
        child: Text(text, style: _sectionLabel(context)),
      );
}

class _MenuItem extends StatelessWidget {
  const _MenuItem(
    this.label, {
    required this.icon,
    this.checked = false,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
        child: Material(
          color:
              checked ? context.fgA(0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 46,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Icon(icon, size: 21, color: context.fg),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (checked)
                      Icon(Icons.check_rounded, size: 20, color: context.fg),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class _MenuDivider extends StatelessWidget {
  const _MenuDivider();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 7),
        child: Container(height: 0.5, color: context.fgA(0.22)),
      );
}

/// قايمة Liquid Glass: لوح زجاج واحد، عناصر بأيقونات، والمختار بيتظلّل بكبسولة.
Future<void> _showMenu(
  BuildContext context,
  S s,
  SortMode sort,
  KindFilter kind,
  void Function(_Act) onSelected,
) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'menu',
    barrierColor: Colors.black26,
    transitionDuration: const Duration(milliseconds: 420),
    // من غير transform على الزجاج: الحجم نفسه بيتفتح من زرار ⋯ (الأنيميشن جوّه pageBuilder)
    transitionBuilder: (ctx, anim, _, child) => child,
    pageBuilder: (ctx, animation, _) {
      final t = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      );
      final fade = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.3, 1.0, curve: Curves.easeOut),
        reverseCurve: const Interval(0.0, 0.6),
      );
      void pick(_Act a) {
        Navigator.of(ctx).pop();
        onSelected(a);
      }

      return Rtl(
        child: SafeArea(
          child: Align(
            alignment: AlignmentDirectional.topEnd,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 66, 16, 0),
              child: AnimatedBuilder(
                  animation: animation,
                  builder: (context, child) {
                    // المنيو بيتفتح من الزرار: العرض والطول بيكبروا (مش scale) بحركة فيها ارتداد خفيف
                    final k = (0.16 + 0.84 * t.value).clamp(0.0, 1.08);
                    return Glass(
                      radius: 32,
                      padding: EdgeInsets.zero,
                      child: Align(
                        alignment: AlignmentDirectional.topEnd,
                        widthFactor: k,
                        heightFactor: k,
                        child: Opacity(
                          opacity: fade.value,
                          child: SizedBox(width: 264, child: child),
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 6, 0, 10),
                    child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _MenuLabel(s.t('الفرز', 'Sort')),
                        _MenuItem(s.t('بالفولدرات', 'By folder'),
                            icon: Icons.folder_rounded,
                            checked: sort == SortMode.folder,
                            onTap: () => pick(_Act.sortFolder)),
                        _MenuItem(s.t('بالتاريخ', 'By date'),
                            icon: Icons.calendar_today_rounded,
                            checked: sort == SortMode.date,
                            onTap: () => pick(_Act.sortDate)),
                        _MenuItem(s.t('بالاسم', 'By name'),
                            icon: Icons.sort_by_alpha_rounded,
                            checked: sort == SortMode.name,
                            onTap: () => pick(_Act.sortName)),
                        const _MenuDivider(),
                        _MenuItem(s.t('فولدر جديد', 'New folder'),
                            icon: Icons.create_new_folder_rounded,
                            onTap: () => pick(_Act.newFolder)),
                        _MenuItem(s.t('تخصيص أيقونة فولدر', 'Customize folder icon'),
                            icon: Icons.palette_rounded,
                            onTap: () => pick(_Act.customizeFolder)),
                        _MenuItem(s.t('استيراد ملفات', 'Import files'),
                            icon: Icons.audio_file_rounded,
                            onTap: () => pick(_Act.importFiles)),
                        _MenuItem(s.t('استيراد فولدر', 'Import folder'),
                            icon: Icons.drive_folder_upload_rounded,
                            onTap: () => pick(_Act.importFolder)),
                        _MenuItem(s.t('نقل ملفات لفولدر', 'Move files'),
                            icon: Icons.drive_file_move_rounded,
                            onTap: () => pick(_Act.moveFiles)),
                        _MenuItem(s.t('تحديث', 'Refresh'),
                            icon: Icons.refresh_rounded,
                            onTap: () => pick(_Act.refresh)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

void _toast(ScaffoldMessengerState m, String text) {
  m.showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: Colors.transparent,
    elevation: 0,
    content: Glass(
      radius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Text(text, style: TextStyle(color: m.context.fg)),
    ),
  ));
}

/// بيوقّف حركة الخلفية وقت السكرول.
Widget _scrollWatch(WidgetRef ref, Widget child) {
  return NotificationListener<ScrollNotification>(
    onNotification: (n) {
      if (n is ScrollStartNotification) {
        ref.read(scrollingProvider.notifier).set(true);
      } else if (n is ScrollEndNotification) {
        ref.read(scrollingProvider.notifier).set(false);
      }
      return false;
    },
    child: child,
  );
}

Future<void> _import(
  BuildContext context,
  S s,
  Future<ImportResult> Function() action,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final r = await action();
    if (r.copied == 0 && r.skipped == 0) return; // اتلغى
    _toast(
      messenger,
      s.t('تم استيراد ${r.copied} ملف', 'Imported ${r.copied} files') +
          (r.skipped > 0
              ? s.t(' · اتخطّى ${r.skipped}', ' · skipped ${r.skipped}')
              : ''),
    );
  } catch (e) {
    _toast(messenger, '${s.t('فشل الاستيراد', 'Import failed')}: $e');
  }
}

Future<void> _createNewFolderDialog(
  BuildContext context,
  WidgetRef ref,
  S s, {
  String parent = '',
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final ctrl = TextEditingController();
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => Rtl(
      child: AlertDialog(
        title: Text(s.t('إنشاء فولدر جديد', 'New folder')),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            hintText: s.t('مثلاً: عمرو دياب أو أفلام', 'e.g. Artist or Clips'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(s.t('إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: Text(s.t('إنشاء', 'Create')),
          ),
        ],
      ),
    ),
  );
  ctrl.dispose();
  if (name == null || name.isEmpty) return;
  final created = await ref
      .read(libraryProvider.notifier)
      .createFolder(name, parent: parent);
  if (created != null) {
    _toast(
      messenger,
      s.t('تم إنشاء فولدر «$created»', 'Created folder "$created"'),
    );
  }
}

class _FolderEntry {
  const _FolderEntry(this.name, this.path, this.count);
  final String name;
  final String path;
  final int count;
}

Widget _emptyMessage(
  BuildContext context,
  S s, {
  bool insideFolder = false,
}) =>
    Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          insideFolder
              ? s.t(
                  'الفولدر ده فاضي لسه.\nدوس على + فوق عشان تضيف ملفات أو انقل إليه ملفات.',
                  'This folder is empty.\nTap + above to add files or move files here.',
                )
              : s.t(
                  'مفيش ملفات هنا.\nدوس على ⋯ فوق ← استيراد ملفات أو فولدر، أو أنشئ فولدر جديد.',
                  'No files here.\nTap ⋯ above → Import files or folder, or create a new folder.',
                ),
          textAlign: TextAlign.center,
          style: TextStyle(height: 1.7, color: context.fg70),
        ),
      ),
    );

/// محتوى فولدر: الفولدرات الفرعية الأول، وبعدها الأغاني اللي جواه مباشرة.
class _FolderBody extends ConsumerStatefulWidget {
  const _FolderBody({required this.path});
  final String path; // فاضي = الجذر

  @override
  ConsumerState<_FolderBody> createState() => _FolderBodyState();
}

class _FolderBodyState extends ConsumerState<_FolderBody> {
  final _ctrl = ScrollController();
  final _firstKey = GlobalKey();
  final _targetKey = GlobalKey();
  double _rowH = 72;
  bool _onScreen = false;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_checkVisible);
  }

  /// الصف الشغّال ظاهر بالكامل على الشاشة؟ (الزرار يختفي وقتها)
  void _checkVisible() {
    var vis = false;
    final ctx = _targetKey.currentContext;
    if (ctx != null && ctx.mounted) {
      final box = ctx.findRenderObject();
      final vp = Scrollable.maybeOf(ctx)?.context.findRenderObject();
      if (box is RenderBox &&
          box.hasSize &&
          vp is RenderBox &&
          vp.hasSize) {
        final top = box.localToGlobal(Offset.zero, ancestor: vp).dy;
        vis = top >= 0 && top + box.size.height <= vp.size.height;
      }
    }
    if (vis != _onScreen && mounted) setState(() => _onScreen = vis);
  }

  @override
  void dispose() {
    _ctrl.removeListener(_checkVisible);
    _ctrl.dispose();
    super.dispose();
  }

  void _measure() {
    final h = (_firstKey.currentContext ?? _targetKey.currentContext)
        ?.size
        ?.height;
    if (h != null && h > 20) _rowH = h;
  }

  /// يوصّل للصف الشغّال: يقفز بالتقدير لحد ما الصف يتبني، وبعدين يظبطه في النص.
  Future<void> _goTo(int index) async {
    for (var i = 0; i < 4; i++) {
      if (!mounted || !_ctrl.hasClients) return;
      if (_targetKey.currentContext != null) break;
      final est = (4 + _rowH * index)
          .clamp(0.0, _ctrl.position.maxScrollExtent)
          .toDouble();
      await _ctrl.animateTo(est,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeInOut);
      await WidgetsBinding.instance.endOfFrame;
    }
    final ctx = _targetKey.currentContext;
    if (ctx != null && ctx.mounted) {
      await Scrollable.ensureVisible(
        ctx,
        alignment: 0.4,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.path;
    final lib = ref.watch(libraryProvider);
    final diskFolders =
        ref.watch(libraryFoldersProvider).value ?? const <String>[];
    final folderIcons = ref.watch(folderIconsProvider);
    final kind = ref.watch(kindFilterProvider);
    final s = ref.watch(stringsProvider);
    final cur = ref.watch(currentItemProvider).value;

    return lib.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('${s.t('حصل خطأ', 'Error')}: $e')),
      data: (all) {
        final target = path.isEmpty ? const <String>[] : p.split(path);
        final folders = <String, _FolderEntry>{};
        final extsByPath = <String, Set<String>>{};
        final tracks = <MediaItem>[];
        final downloadTracks = <MediaItem>[];
        final allNonEmptyFolders = <String>{};

        for (final i in all) {
          if (i.folder.isNotEmpty) {
            allNonEmptyFolders.add(i.folder);
          }
          if (kind == KindFilter.audio && i.isVideo) continue;
          if (kind == KindFilter.video && !i.isVideo) continue;
          if (path.isEmpty && isDownloadsFolder(i.folder)) {
            downloadTracks.add(i);
            continue;
          }
          final parts = i.folder.isEmpty ? const <String>[] : p.split(i.folder);
          if (parts.length < target.length) continue;
          var inside = true;
          for (var k = 0; k < target.length; k++) {
            if (parts[k] != target[k]) {
              inside = false;
              break;
            }
          }
          if (!inside) continue;
          if (parts.length == target.length) {
            tracks.add(i);
          } else {
            final fp = p.joinAll(parts.sublist(0, target.length + 1));
            final old = folders[fp];
            folders[fp] =
                _FolderEntry(parts[target.length], fp, (old?.count ?? 0) + 1);
            extsByPath
                .putIfAbsent(fp, () => <String>{})
                .add(i.ext.toUpperCase());
          }
        }

        // إظهار الفولدرات الفاضية (سواء اتعملت من تطبيق الملفات أو من جوه البرنامج)
        for (final df in diskFolders) {
          if (path.isEmpty && isDownloadsFolder(df)) continue;
          final parts = p.split(df);
          if (parts.length <= target.length) continue;
          var inside = true;
          for (var k = 0; k < target.length; k++) {
            if (parts[k] != target[k]) {
              inside = false;
              break;
            }
          }
          if (!inside) continue;
          final fp = p.joinAll(parts.sublist(0, target.length + 1));
          if (folders.containsKey(fp)) continue;
          final hasAnyMedia = allNonEmptyFolders.any(
            (nf) => nf == fp || nf.startsWith('$fp/') || nf.startsWith('$fp\\'),
          );
          if (!hasAnyMedia) {
            folders[fp] = _FolderEntry(parts[target.length], fp, 0);
          }
        }

        final folderList = folders.values.toList()
          ..sort((a, b) => naturalCompare(a.name, b.name));
        downloadTracks.sort((a, b) => naturalCompare(a.name, b.name));
        tracks.sort((a, b) => naturalCompare(a.name, b.name));

        if (folderList.isEmpty && downloadTracks.isEmpty && tracks.isEmpty) {
          return _emptyMessage(context, s, insideFolder: path.isNotEmpty);
        }

        // الجذر: الفولدرات في جريد كروت زي التصميم (أول كارت hero) —
        // جوّه فولدر: صفوف زي ما هي.
        final useGrid = path.isEmpty && folderList.isNotEmpty;
        final folderSlots = useGrid ? 1 : folderList.length;
        final tracksHeader = path.isEmpty && tracks.isNotEmpty;

        final rows = <Object>[
          if (useGrid)
            _FolderGrid(
              entries: folderList,
              exts: extsByPath,
              onTap: (e) => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => FolderPage(path: e.path, title: e.name),
                ),
              ),
              onLongPress: (e) => _showFolderActions(context, ref, s, e),
            )
          else
            ...folderList,
          if (downloadTracks.isNotEmpty) ...[
            _HeaderRow(s.t('التحميلات', 'Downloads'), downloadTracks.length),
            for (var idx = 0; idx < downloadTracks.length; idx++)
              _TrackRow(downloadTracks[idx], idx),
          ],
          if (tracksHeader)
            _HeaderRow(s.t('الملفات', 'Tracks'), tracks.length),
          for (var idx = 0; idx < tracks.length; idx++) tracks[idx],
        ];

        // فهرس الصف اللي فيه الأغنية الشغّالة (الأغنية نفسها أو الفولدر اللي فيه)
        var targetIndex = -1;
        if (cur != null) {
          if (path.isEmpty && isDownloadsFolder(cur.folder)) {
            final di = downloadTracks.indexWhere((t) => t.path == cur.path);
            if (di >= 0) targetIndex = folderSlots + 1 + di;
          } else {
            final ti = tracks.indexWhere((t) => t.path == cur.path);
            if (ti >= 0) {
              final dlOffset =
                  downloadTracks.isEmpty ? 0 : 1 + downloadTracks.length;
              final thOffset = tracksHeader ? 1 : 0;
              targetIndex = folderSlots + dlOffset + thOffset + ti;
            } else {
              final cp = cur.folder.isEmpty
                  ? const <String>[]
                  : p.split(cur.folder);
              if (cp.length > target.length) {
                var inside = true;
                for (var k = 0; k < target.length; k++) {
                  if (cp[k] != target[k]) {
                    inside = false;
                    break;
                  }
                }
                if (inside) {
                  final fp = p.joinAll(cp.sublist(0, target.length + 1));
                  // في الجريد كارت الفولدرات الواحد: التقفّل للجريد نفسه.
                  targetIndex = useGrid
                      ? 0
                      : folderList.indexWhere((f) => f.path == fp);
                }
              }
            }
          }
        }

        WidgetsBinding.instance.addPostFrameCallback((_) {
          _measure();
          _checkVisible();
        });

        Widget keyed(int index, Widget child) {
          if (index == targetIndex) {
            return KeyedSubtree(key: _targetKey, child: child);
          }
          if (index == 0) return KeyedSubtree(key: _firstKey, child: child);
          return child;
        }

        final list = _scrollWatch(ref, ListView.builder(
          controller: _ctrl,
          padding: EdgeInsets.fromLTRB(
            0,
            4,
            0,
            200 + MediaQuery.paddingOf(context).bottom,
          ),
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final row = rows[index];
            if (row is _FolderEntry) {
              return keyed(
                index,
                _FolderTile(
                  entry: row,
                  style: folderIcons.styleFor(row.path),
                  imagePath: folderIcons.imagePathFor(row.path),
                  subtitle: row.count == 0
                      ? s.t('فولدر فارغ', 'Empty folder')
                      : s.t('${row.count} ملف', '${row.count} files'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => FolderPage(path: row.path, title: row.name),
                    ),
                  ),
                  onLongPress: () =>
                      _showFolderActions(context, ref, s, row),
                ),
              );
            }
            if (row is _FolderGrid) {
              return keyed(index, row);
            }
            if (row is _HeaderRow) {
              return keyed(
                index,
                _SectionHeader(
                  title: row.title,
                  count: row.count,
                  icon: Icons.download_rounded,
                ),
              );
            }
            if (row is _TrackRow) {
              return keyed(
                index,
                _TrackTile(
                  key: ValueKey(row.item.path),
                  item: row.item,
                  onTap: () async {
                    await ref
                        .read(playerProvider)
                        .playQueue(downloadTracks, row.queueIndex);
                    if (row.item.isVideo && context.mounted) {
                      openFullPlayer(context);
                    }
                  },
                ),
              );
            }
            final item = row as MediaItem;
            final t = tracks.indexOf(item);
            return keyed(
              index,
              _TrackTile(
                key: ValueKey(item.path),
                item: item,
                onTap: () async {
                  await ref.read(playerProvider).playQueue(tracks, t);
                  if (item.isVideo && context.mounted) openFullPlayer(context);
                },
              ),
            );
          },
        ));

        if (targetIndex < 0) return list;

        return Stack(
          children: [
            list,
            Positioned(
              left: 0,
              right: 0,
              bottom: MediaQuery.paddingOf(context).bottom + 96,
              child: Center(
                child: IgnorePointer(
                  ignoring: _onScreen,
                  child: AnimatedOpacity(
                    opacity: _onScreen ? 0 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: GlassIconButton(
                  icon: Icons.near_me_rounded,
                  size: 46,
                  iconSize: 22,
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    _goTo(targetIndex);
                  },
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class FolderPage extends ConsumerWidget {
  const FolderPage({super.key, required this.path, required this.title});
  final String path;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasCurrent =
        ref.watch(currentItemProvider.select((v) => v.value != null));
    final s = ref.watch(stringsProvider);

    return Rtl(child: Scaffold(
      body: GlassBackground(
        child: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Row(
                      textDirection: TextDirection.ltr,
                      children: [
                        GlassIconButton(
                          icon: Icons.chevron_left_rounded,
                          size: 46,
                          iconSize: 30,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GlassIconButton(
                          icon: Icons.create_new_folder_rounded,
                          size: 46,
                          iconSize: 22,
                          onPressed: () =>
                              _createNewFolderDialog(context, ref, s, parent: path),
                        ),
                        const SizedBox(width: 8),
                        GlassIconButton(
                          icon: Icons.drive_file_move_rounded,
                          size: 46,
                          iconSize: 22,
                          onPressed: () => _openMultiMoveSheet(
                            context,
                            ref,
                            s,
                            folderFilter: path,
                          ),
                        ),
                        const SizedBox(width: 8),
                        // إضافة ملفات جوّه الفولدر ده بالذات
                        GlassIconButton(
                          icon: Icons.add_rounded,
                          size: 46,
                          iconSize: 26,
                          onPressed: () => _import(
                            context,
                            s,
                            () => ref
                                .read(libraryProvider.notifier)
                                .importFilesInto(path),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: _FolderBody(path: path)),
                ],
              ),
              const _BottomFade(height: 150),
              if (hasCurrent)
                Positioned(
                  left: kDockSideMargin,
                  right: kDockSideMargin,
                  bottom: MediaQuery.paddingOf(context).bottom + 8,
                  child: const MiniPlayer(),
                ),
            ],
          ),
        ),
      ),
    ));
  }
}

/// صف مسطّح بأسلوب iOS: من غير كروت، فاصل رفيع، وتظليل خفيف للصف الشغّال.
class _FlatRow extends StatelessWidget {
  const _FlatRow({
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.active = false,
  });
  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = Theme.of(context).extension<NaghmPalette>()!;

    // صف كارت من التصميم: rounded-xl + حدود خفيفة، والصف الشغّال
    // بيأخذ تدرّج بنفسجي بدل التظليل القديم — من غير فواصل.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Material(
        color: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(NaghmRadii.xl),
        child: Ink(
          decoration: BoxDecoration(
            color: active ? null : scheme.surfaceContainer,
            gradient: active ? palette.trackRowActive : null,
            borderRadius: BorderRadius.circular(NaghmRadii.xl),
            border: Border.all(
              color: active
                  ? NaghmColors.violet.withValues(alpha: 0.4)
                  : scheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            borderRadius: BorderRadius.circular(NaghmRadii.xl),
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

const _kFolderColors = <int>[
  0xFF3A6BFF,
  0xFF5E5CE6,
  0xFFBF5AF2,
  0xFFFF375F,
  0xFFFF9F0A,
  0xFF30D158,
  0xFF32ADE6,
  0xFF636366,
];

const _kFolderIcons = <(String, IconData)>[
  ('folder', Icons.folder_rounded),
  ('music', Icons.music_note_rounded),
  ('album', Icons.album_rounded),
  ('headphones', Icons.headphones_rounded),
  ('mic', Icons.mic_rounded),
  ('piano', Icons.piano_rounded),
  ('eq', Icons.graphic_eq_rounded),
  ('podcasts', Icons.podcasts_rounded),
  ('star', Icons.star_rounded),
  ('heart', Icons.favorite_rounded),
  ('fire', Icons.local_fire_department_rounded),
  ('bolt', Icons.bolt_rounded),
  ('night', Icons.nightlight_round),
  ('sun', Icons.wb_sunny_rounded),
  ('sparkles', Icons.auto_awesome_rounded),
  ('video', Icons.videocam_rounded),
  ('movie', Icons.movie_rounded),
  ('car', Icons.directions_car_rounded),
  ('game', Icons.sports_esports_rounded),
  ('diamond', Icons.diamond_rounded),
];

IconData _folderIconData(String? id) {
  for (final e in _kFolderIcons) {
    if (e.$1 == id) return e.$2;
  }
  return Icons.folder_rounded;
}

class _FolderAvatar extends StatelessWidget {
  const _FolderAvatar({
    this.style,
    this.imagePath,
    this.size = 56,
    this.radius = 13,
  });

  final FolderIconStyle? style;
  final String? imagePath;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (imagePath != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.file(
          File(imagePath!),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _presetBox(),
        ),
      );
    }
    return _presetBox();
  }

  Widget _presetBox() {
    final baseColor = Color(style?.colorHex ?? _kFolderColors.first);
    final endColor = Color.lerp(baseColor, Colors.black, 0.52) ?? baseColor;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [baseColor, endColor],
        ),
      ),
      child: Icon(
        _folderIconData(style?.iconId),
        color: Colors.white,
        size: size * 0.5,
      ),
    );
  }
}

Future<void> _openFolderCustomizeChooser(
  BuildContext context,
  WidgetRef ref,
  S s,
) async {
  final allFolders = await listLibraryFolders();
  final folders = [
    for (final f in allFolders)
      if (!isDownloadsFolder(f)) f,
  ];
  if (!context.mounted) return;
  if (folders.isEmpty) {
    _toast(
      ScaffoldMessenger.of(context),
      s.t('لا توجد فولدرات حالياً', 'No folders yet'),
    );
    return;
  }
  final chosen = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    isScrollControlled: true,
    builder: (ctx) => Consumer(
      builder: (ctx, modalRef, _) {
        final iconsState = modalRef.watch(folderIconsProvider);
        return Rtl(
          child: GlassSheet(
            radius: 28,
            child: SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.65,
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 12),
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: ctx.fg38,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                        child: Text(
                          s.t('اختر فولدر لتخصيصه', 'Choose a folder'),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                          itemCount: folders.length,
                          itemBuilder: (_, i) {
                            final f = folders[i];
                            return ListTile(
                              leading: _FolderAvatar(
                                style: iconsState.styleFor(f),
                                imagePath: iconsState.imagePathFor(f),
                                size: 42,
                                radius: 10,
                              ),
                              title: Text(
                                f,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              onTap: () => Navigator.of(ctx).pop(f),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
  if (!context.mounted || chosen == null) return;
  await _openFolderIconPicker(
    context,
    ref,
    s,
    _FolderEntry(p.basename(chosen), chosen, 0),
  );
}

Future<void> _openFolderIconPicker(
  BuildContext context,
  WidgetRef ref,
  S s,
  _FolderEntry entry,
) async {
  Future<void> pickCustomImage(FileType type, {List<String>? exts}) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: type,
        allowedExtensions: exts,
        allowMultiple: false,
      );
      final path = result?.files.singleOrNull?.path;
      if (path == null) return;
      final ok = await ref
          .read(folderIconsProvider.notifier)
          .setImage(entry.path, path);
      if (context.mounted && ok) {
        Navigator.of(context).pop();
        _toast(
          messenger,
          s.t('تم تعيين صورة الفولدر', 'Folder photo updated'),
        );
      }
    } catch (_) {
      _toast(messenger, s.t('تعذّر اختيار الصورة', 'Could not pick image'));
    }
  }

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    isScrollControlled: true,
    builder: (ctx) => Consumer(
      builder: (ctx, modalRef, _) {
        final iconsState = modalRef.watch(folderIconsProvider);
        final curStyle = iconsState.styleFor(entry.path);
        final curImage = iconsState.imagePathFor(entry.path);
        final selectedColor = curStyle?.colorHex ?? _kFolderColors.first;
        final selectedIcon = curStyle?.iconId ?? 'folder';
        final hasCustom = curStyle != null && !curStyle.isEmpty;

        return Rtl(
          child: GlassSheet(
            radius: 28,
            child: SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
                ),
                child: SingleChildScrollView(
                  child: Material(
                    type: MaterialType.transparency,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                      child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: ctx.fg38,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          _FolderAvatar(
                            style: curStyle,
                            imagePath: curImage,
                            size: 56,
                            radius: 14,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  s.t(
                                    'اختر أيقونة ولون أو صورة مخصّصة',
                                    'Pick an icon & color or a custom photo',
                                  ),
                                  style:
                                      TextStyle(fontSize: 12, color: ctx.fg54),
                                ),
                              ],
                            ),
                          ),
                          if (hasCustom)
                            TextButton(
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                modalRef
                                    .read(folderIconsProvider.notifier)
                                    .removeFolder(entry.path);
                              },
                              child: Text(s.t('افتراضي', 'Reset')),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => pickCustomImage(FileType.image),
                              icon: const Icon(Icons.photo_library_rounded,
                                  size: 18),
                              label: Text(s.t('صورة من المعرض', 'From Photos')),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => pickCustomImage(
                                FileType.custom,
                                exts: const [
                                  'jpg',
                                  'jpeg',
                                  'png',
                                  'webp',
                                  'heic',
                                  'heif',
                                ],
                              ),
                              icon:
                                  const Icon(Icons.folder_open_rounded, size: 18),
                              label: Text(s.t('من الملفات', 'From Files')),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        s.t('لون الأيقونة', 'Color'),
                        style: _sectionLabel(ctx),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 36,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _kFolderColors.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (_, i) {
                            final hex = _kFolderColors[i];
                            final active =
                                curImage == null && selectedColor == hex;
                            return GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                modalRef
                                    .read(folderIconsProvider.notifier)
                                    .setPreset(
                                      entry.path,
                                      iconId: selectedIcon,
                                      colorHex: hex,
                                    );
                              },
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Color(hex),
                                  border: Border.all(
                                    color: active
                                        ? Colors.white
                                        : Colors.transparent,
                                    width: 2.5,
                                  ),
                                ),
                                child: active
                                    ? const Icon(
                                        Icons.check_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      )
                                    : null,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        s.t('الأيقونة', 'Icon'),
                        style: _sectionLabel(ctx),
                      ),
                      const SizedBox(height: 10),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _kFolderIcons.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 5,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 1,
                        ),
                        itemBuilder: (_, i) {
                          final (id, iconData) = _kFolderIcons[i];
                          final active = curImage == null && selectedIcon == id;
                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              modalRef
                                  .read(folderIconsProvider.notifier)
                                  .setPreset(
                                    entry.path,
                                    iconId: id,
                                    colorHex: selectedColor,
                                  );
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                color: active
                                    ? Color(selectedColor)
                                        .withValues(alpha: 0.28)
                                    : ctx.fgA(0.07),
                                border: Border.all(
                                  color: active
                                      ? Color(selectedColor)
                                      : ctx.fgA(0.12),
                                  width: active ? 1.8 : 0.8,
                                ),
                              ),
                              child: Icon(
                                iconData,
                                size: 24,
                                color: active ? Colors.white : ctx.fg70,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: Text(s.t('تم', 'Done')),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
      },
    ),
  );
}

Future<void> _showFolderActions(
  BuildContext context,
  WidgetRef ref,
  S s,
  _FolderEntry entry,
) async {
  final act = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (ctx) => Rtl(
      child: GlassSheet(
        radius: 28,
        child: SafeArea(
          top: false,
          child: Material(
            type: MaterialType.transparency,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: ctx.fg38,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    entry.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    leading: const Icon(Icons.palette_rounded),
                    title: Text(s.t(
                      'تغيير أيقونة أو صورة الفولدر',
                      'Change folder icon or photo',
                    )),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    onTap: () => Navigator.of(ctx).pop('icon'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.add_rounded),
                    title: Text(s.t('استيراد ملفات هنا', 'Import files here')),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    onTap: () => Navigator.of(ctx).pop('import'),
                  ),
                  if (entry.count == 0)
                    ListTile(
                      leading: const Icon(Icons.delete_rounded,
                          color: Color(0xFFFF453A)),
                      title: Text(
                        s.t('حذف الفولدر الفارغ', 'Delete empty folder'),
                        style: const TextStyle(color: Color(0xFFFF453A)),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      onTap: () => Navigator.of(ctx).pop('delete'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  if (!context.mounted || act == null) return;
  if (act == 'icon') {
    await _openFolderIconPicker(context, ref, s, entry);
  } else if (act == 'import') {
    await _import(
      context,
      s,
      () => ref.read(libraryProvider.notifier).importFilesInto(entry.path),
    );
  } else if (act == 'delete') {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ref
        .read(libraryProvider.notifier)
        .deleteEmptyFolder(entry.path);
    if (ok) {
      _toast(
        messenger,
        s.t('تم حذف فولدر «${entry.name}»', 'Deleted folder "${entry.name}"'),
      );
    }
  }
}

class _FolderTile extends StatelessWidget {
  const _FolderTile({
    required this.entry,
    required this.subtitle,
    required this.onTap,
    this.onLongPress,
    this.style,
    this.imagePath,
  });
  final _FolderEntry entry;
  final String subtitle;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final FolderIconStyle? style;
  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    return _FlatRow(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Row(
        children: [
          _FolderAvatar(style: style, imagePath: imagePath),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 13, color: context.fg54),
                ),
              ],
            ),
          ),
          Icon(
            Directionality.of(context) == TextDirection.rtl
                ? Icons.chevron_left_rounded
                : Icons.chevron_right_rounded,
            color: context.fg38,
          ),
        ],
      ),
    );
  }
}

/// عنوان قسم من التصميم: الاسم بخط العرض + عدّاد mono على الطرف،
/// وأيقونة اختيارية على الشمال (مثلاً أيقونة التحميلات).
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.count,
    this.icon,
  });

  final String title;
  final int count;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NaghmSpacing.pageMargin,
        20,
        NaghmSpacing.pageMargin,
        8,
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: scheme.secondary),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: NaghmText.cardTitle.copyWith(color: scheme.onSurface),
            ),
          ),
          Text(
            '$count',
            style: NaghmText.monoMd.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// جريد فولدرات الجذر من التصميم (Curated Folders Grid): كروت عمودين —
/// أول كارت hero بتدرّج بنفسجي، والباقي كروت surface — كل كارت فيه
/// الأيقونة + شارة العدد + الاسم بخط العرض + سطر mono.
class _FolderGrid extends ConsumerWidget {
  const _FolderGrid({
    required this.entries,
    required this.exts,
    required this.onTap,
    required this.onLongPress,
  });

  final List<_FolderEntry> entries;
  final Map<String, Set<String>> exts;
  final void Function(_FolderEntry) onTap;
  final void Function(_FolderEntry) onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final icons = ref.watch(folderIconsProvider);
    final scheme = Theme.of(context).colorScheme;
    final palette = Theme.of(context).extension<NaghmPalette>()!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NaghmSpacing.pageMargin,
        16,
        NaghmSpacing.pageMargin,
        4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.t('الفولدرات', 'Folders'),
                  style:
                      NaghmText.cardTitle.copyWith(color: scheme.onSurface),
                ),
              ),
              Text(
                s.t('بالفولدرات', 'By folder').toUpperCase(),
                style: NaghmText.monoMd
                    .copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.4,
            ),
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final e = entries[index];
              final isHero = index == 0;
              final count = e.count.toString().padLeft(2, '0');
              final extList = exts[e.path] ?? const <String>{};
              final sub = extList.isEmpty
                  ? (e.count == 0
                      ? s.t('فولدر فارغ', 'Empty folder')
                      : s.t('${e.count} ملف', '${e.count} files'))
                  : extList.take(2).join(' · ');

              return Material(
                color: Colors.transparent,
                clipBehavior: Clip.antiAlias,
                borderRadius: BorderRadius.circular(NaghmRadii.xl),
                child: Ink(
                  decoration: BoxDecoration(
                    gradient: isHero ? palette.folderCard : null,
                    color: isHero ? null : scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(NaghmRadii.xl),
                    border: Border.all(
                      color: isHero
                          ? NaghmColors.violet.withValues(alpha: 0.5)
                          : scheme.outlineVariant.withValues(alpha: 0.6),
                    ),
                    boxShadow: isHero
                        ? [
                            BoxShadow(
                              color:
                                  NaghmColors.violet.withValues(alpha: 0.14),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ]
                        : null,
                  ),
                  child: InkWell(
                    onTap: () => onTap(e),
                    onLongPress: () => onLongPress(e),
                    borderRadius: BorderRadius.circular(NaghmRadii.xl),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              _FolderAvatar(
                                style: icons.styleFor(e.path),
                                imagePath: icons.imagePathFor(e.path),
                                size: 28,
                                radius: 8,
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  gradient: isHero ? palette.action : null,
                                  color: isHero
                                      ? null
                                      : scheme.surfaceContainerHigh,
                                  borderRadius:
                                      BorderRadius.circular(NaghmRadii.pill),
                                  border: isHero
                                      ? null
                                      : Border.all(
                                          color: scheme.outlineVariant
                                              .withValues(alpha: 0.6),
                                        ),
                                ),
                                child: Text(
                                  count,
                                  style: NaghmText.monoMd.copyWith(
                                    color: isHero
                                        ? Colors.white
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: NaghmText.cardTitle
                                    .copyWith(color: scheme.onSurface),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                sub,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: NaghmText.monoMd.copyWith(
                                  color: isHero
                                      ? scheme.secondary
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SectionList extends ConsumerWidget {
  const _SectionList({required this.sections});
  final List<MediaSection> sections;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    if (sections.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            s.t(
              'مفيش ملفات لسه.\nاستورد أغانيك من زرار الاستيراد، أو حطها في فولدر Naghm '
                  'وبعدها اضغط تحديث. الفولدرات هتتحفظ زي ما هي.',
              'No files yet.\nMove your files into the Naghm folder on your device, '
                  'then tap Refresh. Folders are kept as they are.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(height: 1.7, color: context.fg70),
          ),
        ),
      );
    }

    final rows = <_Row>[];
    final queue = <MediaItem>[];
    for (final s in sections) {
      rows.add(_HeaderRow(s.title, s.items.length));
      for (final i in s.items) {
        rows.add(_TrackRow(i, queue.length));
        queue.add(i);
      }
    }

    return _scrollWatch(ref, ListView.builder(
      padding: EdgeInsets.fromLTRB(
        0,
        4,
        0,
        200 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final row = rows[index];
        return switch (row) {
          _HeaderRow() => _SectionHeader(
              title: row.title,
              count: row.count,
            ),
          _TrackRow() => _TrackTile(
              key: ValueKey(row.item.path),
              item: row.item,
              onTap: () async {
                final c = ref.read(playerProvider);
                await c.playQueue(queue, row.queueIndex);
                if (row.item.isVideo && context.mounted) {
                  openFullPlayer(context);
                }
              },
            ),
        };
      },
    ));
  }
}

Future<bool> _confirmDeleteDialog(BuildContext context, S s, MediaItem item) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => Rtl(
      child: AlertDialog(
        title: Text(s.t('تأكيد الحذف', 'Confirm Delete')),
        content: Text(
          s.t(
            'هل أنت متأكد من حذف «${item.name}» نهائياً من الجهاز؟',
            'Are you sure you want to permanently delete "${item.name}" from your device?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.t('إلغاء', 'Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF453A),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.t('حذف', 'Delete')),
          ),
        ],
      ),
    ),
  );
  return res == true;
}

Future<void> _deleteItemConfirmed(
  BuildContext context,
  WidgetRef ref,
  S s,
  MediaItem item,
) async {
  final messenger = ScaffoldMessenger.of(context);
  await ref.read(libraryProvider.notifier).deleteItem(item);
  _toast(messenger, s.t('تم حذف ${item.name}', 'Deleted ${item.name}'));
}

Future<void> _moveItemsToFolder(
  BuildContext context,
  WidgetRef ref,
  S s,
  List<MediaItem> items,
) async {
  if (items.isEmpty) return;
  final currentFolders = {for (final i in items) i.folder};
  final singleCurrent = currentFolders.length == 1 ? currentFolders.first : null;
  final folders = await listLibraryFolders();
  if (!context.mounted) return;

  final dest = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (_) => _MoveFolderSheet(
      initialFolders: folders,
      currentFolder: singleCurrent,
      count: items.length,
    ),
  );
  if (dest == null || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  final moved = await ref.read(libraryProvider.notifier).moveItems(items, dest);
  if (moved > 0) {
    final destLabel = dest.isEmpty
        ? s.t('المجلد الرئيسي', 'Main folder')
        : (dest == kDownloadsFolder ? s.t('التحميلات', 'Downloads') : dest);
    _toast(
      messenger,
      s.t('تم نقل $moved ملف إلى $destLabel', 'Moved $moved file(s) to $destLabel'),
    );
  }
}

Future<void> _openMultiMoveSheet(
  BuildContext context,
  WidgetRef ref,
  S s, {
  String? folderFilter,
}) async {
  final all = ref.read(libraryProvider).value ?? const <MediaItem>[];
  final kind = ref.read(kindFilterProvider);
  final candidates = all.where((i) {
    if (kind == KindFilter.audio && i.isVideo) return false;
    if (kind == KindFilter.video && !i.isVideo) return false;
    if (folderFilter != null && folderFilter.isNotEmpty) {
      return i.folder == folderFilter ||
          i.folder.startsWith('$folderFilter/') ||
          i.folder.startsWith('$folderFilter\\');
    }
    return true;
  }).toList()
    ..sort((a, b) => naturalCompare(a.name, b.name));

  if (candidates.isEmpty) {
    _toast(ScaffoldMessenger.of(context), s.t('مفيش ملفات متاحة للنقل', 'No files to move'));
    return;
  }

  final picked = await showModalBottomSheet<List<MediaItem>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (_) => _MultiSelectMoveSheet(items: candidates),
  );
  if (picked == null || picked.isEmpty || !context.mounted) return;
  await _moveItemsToFolder(context, ref, s, picked);
}

Future<void> _showTrackActions(
  BuildContext context,
  WidgetRef ref,
  S s,
  MediaItem item,
) async {
  final act = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (ctx) => Rtl(
      child: GlassSheet(
        radius: 28,
        child: SafeArea(
          top: false,
          child: Material(
            type: MaterialType.transparency,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: ctx.fg38,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    leading: const Icon(Icons.drive_file_move_rounded),
                    title: Text(s.t('نقل إلى فولدر آخر', 'Move to folder')),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    onTap: () => Navigator.of(ctx).pop('move'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.checklist_rounded),
                    title: Text(s.t('تحديد عدة ملفات ونقلها', 'Select multiple to move')),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    onTap: () => Navigator.of(ctx).pop('multi'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.delete_rounded, color: Color(0xFFFF453A)),
                    title: Text(
                      s.t('حذف الملف', 'Delete file'),
                      style: const TextStyle(color: Color(0xFFFF453A)),
                    ),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    onTap: () => Navigator.of(ctx).pop('delete'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  if (!context.mounted || act == null) return;
  if (act == 'move') {
    await _moveItemsToFolder(context, ref, s, [item]);
  } else if (act == 'multi') {
    await _openMultiMoveSheet(
      context,
      ref,
      s,
      folderFilter: item.folder.isEmpty ? null : item.folder,
    );
  } else if (act == 'delete') {
    final ok = await _confirmDeleteDialog(context, s, item);
    if (ok && context.mounted) {
      await _deleteItemConfirmed(context, ref, s, item);
    }
  }
}

class _MoveFolderSheet extends ConsumerStatefulWidget {
  const _MoveFolderSheet({
    required this.initialFolders,
    required this.currentFolder,
    required this.count,
  });

  final List<String> initialFolders;
  final String? currentFolder;
  final int count;

  @override
  ConsumerState<_MoveFolderSheet> createState() => _MoveFolderSheetState();
}

class _MoveFolderSheetState extends ConsumerState<_MoveFolderSheet> {
  late final List<String> _folders = [...widget.initialFolders];

  Future<void> _createFolder(S s) async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => Rtl(
        child: AlertDialog(
          title: Text(s.t('اسم الفولدر الجديد', 'New folder name')),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: InputDecoration(
              hintText: s.t('مثلاً: عمرو دياب أو أفلام', 'e.g. Artist or Clips'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(s.t('إلغاء', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: Text(s.t('إنشاء ونقل', 'Create & Move')),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty || !mounted) return;
    final created = await ref
        .read(libraryProvider.notifier)
        .createFolder(name);
    if (created != null && mounted) Navigator.of(context).pop(created);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final options = <(String, String, IconData)>[
      ('', s.t('المجلد الرئيسي', 'Main folder'), Icons.home_rounded),
      (kDownloadsFolder, s.t('التحميلات', 'Downloads'), Icons.download_rounded),
      for (final f in _folders)
        if (f != kDownloadsFolder) (f, f, Icons.folder_rounded),
    ];

    return Rtl(
      child: DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (ctx, scrollCtrl) => GlassSheet(
          radius: 30,
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.fg38,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.t(
                            'نقل ${widget.count} ملف إلى...',
                            'Move ${widget.count} file(s) to...',
                          ),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _createFolder(s),
                        icon: const Icon(Icons.create_new_folder_rounded, size: 18),
                        label: Text(s.t('فولدر جديد', 'New folder')),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollCtrl,
                    padding: EdgeInsets.fromLTRB(
                      12,
                      4,
                      12,
                      20 + MediaQuery.paddingOf(context).bottom,
                    ),
                    itemCount: options.length,
                    itemBuilder: (context, index) {
                      final opt = options[index];
                      final isCurrent = widget.currentFolder == opt.$1;
                      return ListTile(
                        leading: Icon(
                          opt.$3,
                          color: isCurrent ? context.fg38 : NaghmColors.violet,
                        ),
                        title: Text(
                          opt.$2,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: isCurrent ? context.fg54 : context.fg,
                          ),
                        ),
                        trailing: isCurrent
                            ? Text(
                                s.t('الحالي', 'Current'),
                                style: TextStyle(fontSize: 12, color: context.fg38),
                              )
                            : null,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        onTap: isCurrent
                            ? null
                            : () => Navigator.of(context).pop(opt.$1),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MultiSelectMoveSheet extends ConsumerStatefulWidget {
  const _MultiSelectMoveSheet({required this.items});
  final List<MediaItem> items;

  @override
  ConsumerState<_MultiSelectMoveSheet> createState() =>
      _MultiSelectMoveSheetState();
}

class _MultiSelectMoveSheetState extends ConsumerState<_MultiSelectMoveSheet> {
  final Set<String> _picked = {};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final filtered = _query.trim().isEmpty
        ? widget.items
        : widget.items
            .where((i) =>
                i.name.toLowerCase().contains(_query.trim().toLowerCase()))
            .toList();

    return Rtl(
      child: DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (ctx, scrollCtrl) => GlassSheet(
          radius: 30,
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.fg38,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.t(
                            'تحديد ملفات للنقل (${_picked.length})',
                            'Select files to move (${_picked.length})',
                          ),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            if (_picked.length == filtered.length) {
                              _picked.clear();
                            } else {
                              _picked.addAll(filtered.map((e) => e.path));
                            }
                          });
                        },
                        child: Text(_picked.length == filtered.length
                            ? s.t('إلغاء الكل', 'Clear')
                            : s.t('تحديد الكل', 'Select all')),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: s.t('بحث...', 'Search...'),
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: context.fgA(0.06),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.builder(
                    controller: scrollCtrl,
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      final checked = _picked.contains(item.path);
                      return CheckboxListTile(
                        value: checked,
                        onChanged: (_) => setState(() {
                          if (!checked) {
                            _picked.add(item.path);
                          } else {
                            _picked.remove(item.path);
                          }
                        }),
                        title: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${item.ext} · ${item.folder.isEmpty ? s.t('الرئيسي', 'Main') : item.folder}',
                          style: TextStyle(fontSize: 12, color: context.fg54),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    8,
                    16,
                    14 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _picked.isEmpty
                          ? null
                          : () {
                              final selected = widget.items
                                  .where((i) => _picked.contains(i.path))
                                  .toList();
                              Navigator.of(context).pop(selected);
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: NaghmColors.violetDeep,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: const Icon(Icons.drive_file_move_rounded),
                      label: Text(
                        s.t('نقل (${_picked.length})', 'Move (${_picked.length})'),
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TrackTile extends ConsumerWidget {
  const _TrackTile({super.key, required this.item, required this.onTap});
  final MediaItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final active = ref.watch(
      currentItemProvider.select((v) => v.value?.path == item.path),
    );

    final fav = ref.watch(
      favoritesProvider.select((f) => f.contains(favKey(item))),
    );
    final scheme = Theme.of(context).colorScheme;

    final deleteBg = Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: BoxDecoration(
        color: const Color(0xFFFF453A),
        borderRadius: BorderRadius.circular(16),
      ),
      alignment: Alignment.centerRight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.delete_rounded, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            s.t('حذف', 'Delete'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    return Dismissible(
      key: ValueKey('dismiss_${item.path}'),
      // السحب ناحية الشمال دايماً سواء التطبيق عربي أو إنجليزي
      direction: isRtl ? DismissDirection.startToEnd : DismissDirection.endToStart,
      background: deleteBg,
      secondaryBackground: deleteBg,
      confirmDismiss: (_) => _confirmDeleteDialog(context, s, item),
      onDismissed: (_) => _deleteItemConfirmed(context, ref, s, item),
      child: _FlatRow(
        active: active,
        onTap: onTap,
        onLongPress: () => _showTrackActions(context, ref, s, item),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Artwork(
                    path: item.path,
                    size: 44,
                    radius: 8,
                    isVideo: item.isVideo,
                  ),
                  if (active)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: Colors.black54,
                      ),
                      child:
                          const Icon(Icons.graphic_eq_rounded, color: Colors.white),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NaghmText.cardTitle.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${item.ext.toUpperCase()} · ${formatSize(item.size)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NaghmText.monoMd.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => ref.read(favoritesProvider.notifier).toggle(item),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(
                  fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  size: 22,
                  color: fav ? scheme.tertiary : context.fg38,
                ),
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _showTrackActions(context, ref, s, item),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 2, 8),
                child: Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: context.fg38,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class _KindHeader {
  const _KindHeader(this.title, this.icon, this.count);
  final String title;
  final IconData icon;
  final int count;
}

/// تاب المفضلة: صوت ثم فيديو، وجوّه كل نوع الملفات متقسّمة بالفولدر (الفنان) ومترتبة بالاسم.
class _FavoritesBody extends ConsumerWidget {
  const _FavoritesBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fav = ref.watch(favoriteItemsProvider);
    final s = ref.watch(stringsProvider);

    return fav.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('${s.t('حصل خطأ', 'Error')}: $e')),
      data: (items) {
        if (items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                s.t(
                  'لسه مفيش مفضّلات.\nدوس على القلب ♥ جنب أي أغنية أو فيديو، أو من شاشة التشغيل، وهتلاقيه هنا.',
                  'No favorites yet.\nTap the heart ♥ next to any track or video, or in the player, and it will show up here.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.7, color: context.fg70),
              ),
            ),
          );
        }

        final rows = <Object>[];
        final queue = <MediaItem>[];

        void addKind(String title, IconData icon, List<MediaItem> list) {
          if (list.isEmpty) return;
          rows.add(_KindHeader(title, icon, list.length));
          final groups = <String, List<MediaItem>>{};
          for (final i in list) {
            groups.putIfAbsent(i.folder, () => []).add(i);
          }
          final keys = groups.keys.toList()
            ..sort((a, b) => a.isEmpty
                ? (b.isEmpty ? 0 : -1)
                : (b.isEmpty ? 1 : naturalCompare(a, b)));
          for (final k in keys) {
            final g = groups[k]!
              ..sort((a, b) => naturalCompare(a.name, b.name));
            rows.add(_HeaderRow(
                k.isEmpty
                    ? s.t('المجلد الرئيسي', 'Main folder')
                    : (k == kDownloadsFolder
                        ? s.t('التحميلات', 'Downloads')
                        : k),
                g.length));
            for (final i in g) {
              rows.add(_TrackRow(i, queue.length));
              queue.add(i);
            }
          }
        }

        addKind(s.t('المزيكا', 'Music'), Icons.music_note_rounded,
            items.where((i) => !i.isVideo).toList());
        addKind(s.t('الفيديو', 'Videos'), Icons.videocam_rounded,
            items.where((i) => i.isVideo).toList());

        return ListView.builder(
          padding: EdgeInsets.fromLTRB(
            0,
            4,
            0,
            200 + MediaQuery.paddingOf(context).bottom,
          ),
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final row = rows[index];
            if (row is _KindHeader) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 2),
                child: Row(
                  children: [
                    Icon(row.icon,
                        size: 20,
                        color: Theme.of(context).colorScheme.secondary),
                    const SizedBox(width: 8),
                    Text(
                      '${row.title}  ·  ${row.count}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              );
            }
            if (row is _HeaderRow) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                child: Text(
                  '${row.title}  ·  ${row.count}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: context.fg70,
                  ),
                ),
              );
            }
            final t = row as _TrackRow;
            return _TrackTile(
              key: ValueKey(t.item.path),
              item: t.item,
              onTap: () async {
                await ref.read(playerProvider).playQueue(queue, t.queueIndex);
                if (t.item.isVideo && context.mounted) openFullPlayer(context);
              },
            );
          },
        );
      },
    );
  }
}


// ───────────────────────── الإعدادات ─────────────────────────

/// صف ثابت في «حول»: اسم المطوّر من غير سهم ولا أكشن.
class _CreditRow extends StatelessWidget {
  const _CreditRow({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Icon(icon, size: 22, color: context.fg54),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: context.fg70,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(height: 0.5, color: context.fgA(0.10)),
        ));
      }
      rows.add(children[i]);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Text(title, style: _sectionLabel(context)),
          ),
          Container(
            decoration: BoxDecoration(
              color: context.fgA(0.07),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: context.fgA(0.10), width: 0.5),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(children: rows),
          ),
        ],
      ),
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(icon, size: 22, color: context.fg),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w500),
                  ),
                ),
                if (selected)
                  const Icon(Icons.check_rounded,
                      size: 22, color: NaghmColors.violet),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(icon, size: 22, color: context.fg),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w500),
                  ),
                ),
                Icon(Icons.chevron_right_rounded,
                    size: 22, color: context.fg54),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsBody extends ConsumerWidget {
  const _SettingsBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(langProvider);
    final mode = ref.watch(themeModeProvider);

    void setLang(AppLang l) {
      if (ref.read(langProvider) != l) ref.read(langProvider.notifier).toggle();
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        200 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _SettingsGroup(
          title: s.t('اللغة', 'Language'),
          children: [
            _ChoiceRow(
              icon: Icons.translate_rounded,
              label: 'العربية',
              selected: lang == AppLang.ar,
              onTap: () => setLang(AppLang.ar),
            ),
            _ChoiceRow(
              icon: Icons.language_rounded,
              label: 'English',
              selected: lang == AppLang.en,
              onTap: () => setLang(AppLang.en),
            ),
          ],
        ),
        _SettingsGroup(
          title: s.t('المظهر', 'Appearance'),
          children: [
            _ChoiceRow(
              icon: Icons.dark_mode_rounded,
              label: s.t('داكن', 'Dark'),
              selected: mode == ThemeMode.dark,
              onTap: () =>
                  ref.read(themeModeProvider.notifier).set(ThemeMode.dark),
            ),
            _ChoiceRow(
              icon: Icons.light_mode_rounded,
              label: s.t('فاتح', 'Light'),
              selected: mode == ThemeMode.light,
              onTap: () =>
                  ref.read(themeModeProvider.notifier).set(ThemeMode.light),
            ),
            _ChoiceRow(
              icon: Icons.brightness_auto_rounded,
              label: s.t('زي النظام', 'System'),
              selected: mode == ThemeMode.system,
              onTap: () =>
                  ref.read(themeModeProvider.notifier).set(ThemeMode.system),
            ),
          ],
        ),
        _SettingsGroup(
          title: s.t('حول', 'About'),
          children: [
            _CreditRow(
              icon: Icons.person_outline_rounded,
              label: s.t('تطوير Amr Mostafa Elgendy',
                  'Developed by Amr Mostafa Elgendy'),
            ),
            _NavRow(
              icon: Icons.description_outlined,
              label: s.t('شروط الخدمة', 'Terms of Service'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TermsPage()),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

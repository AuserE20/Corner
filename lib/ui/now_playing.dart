import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../models/media_item.dart';
import '../state/providers.dart';
import 'artwork.dart';
import 'glass.dart';
import 'theme/naghm_theme.dart';

String formatSize(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB'];
  var v = bytes.toDouble();
  var u = 0;
  while (v >= 1024 && u < units.length - 1) {
    v /= 1024;
    u++;
  }
  return '${v.toStringAsFixed(u == 0 ? 0 : 1)} ${units[u]}';
}

String formatDuration(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

void openFullPlayer(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const FullPlayerPage(),
    ),
  );
}

/// تنسيق m:ss للوقت المنقضي/الإجمالي في الميني بلاير.
String _mmss(Duration d) {
  final m = d.inMinutes.toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

class MiniPlayer extends ConsumerStatefulWidget {
  const MiniPlayer({super.key});

  @override
  ConsumerState<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends ConsumerState<MiniPlayer> {
  double _dragY = 0;
  bool _dragging = false;

  Future<void> _dismissTrack(PlayerController ctrl) async {
    HapticFeedback.mediumImpact();
    setState(() {
      _dragging = false;
      _dragY = 0;
    });
    await ctrl.stopAndClear();
    ref.invalidate(currentItemProvider);
  }

  @override
  Widget build(BuildContext context) {
    final item = ref.watch(currentItemProvider).value;
    final playing = ref.watch(playingProvider).value ?? false;
    final ctrl = ref.watch(playerProvider);
    if (item == null) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final palette = Theme.of(context).extension<NaghmPalette>()!;
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final dur = ref.watch(durationProvider).value ?? Duration.zero;
    // من غير مدة معروفة (ملف غريب/بث) — الشريط ممتلئ زي التصميم.
    final double frac = dur.inMilliseconds > 0
        ? (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0).toDouble()
        : 1.0;
    final elapsed = _mmss(pos);
    final total = _mmss(dur);

    final opacity = (1 - (_dragY / 110)).clamp(0.35, 1.0);

    // opaque: المنطقة الشفافة/الـ platform view بتخلّي اللمس يعدّي للقايمة اللي وراها
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => openFullPlayer(context),
      onVerticalDragStart: (_) => setState(() => _dragging = true),
      onVerticalDragUpdate: (d) {
        final next = (_dragY + d.delta.dy).clamp(0.0, 120.0);
        if (next != _dragY) setState(() => _dragY = next);
      },
      onVerticalDragEnd: (d) {
        final vy = d.velocity.pixelsPerSecond.dy;
        if (_dragY > 28 || vy > 240) {
          _dismissTrack(ctrl);
        } else {
          setState(() {
            _dragging = false;
            _dragY = 0;
          });
        }
      },
      onVerticalDragCancel: () => setState(() {
        _dragging = false;
        _dragY = 0;
      }),
      child: AnimatedOpacity(
        duration: _dragging ? Duration.zero : const Duration(milliseconds: 180),
        opacity: opacity,
        child: AnimatedContainer(
          duration:
              _dragging ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(0, _dragY, 0),
          child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: palette.miniPlayer,
                borderRadius: BorderRadius.circular(NaghmRadii.xl),
                border: Border.all(
                  color: NaghmColors.violet.withValues(alpha: 0.4),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 28,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(NaghmRadii.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // شريط التقدّم العلوي: تدرّج الهوية الثلاثي على عرض
                    // الفعل — دايماً LTR زي سكروبر التصميم.
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: SizedBox(
                        height: 4,
                        width: double.infinity,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: frac,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: palette.accent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          Artwork(
                            path: item.path,
                            size: 44,
                            radius: 8,
                            isVideo: item.isVideo,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  item.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: NaghmText.cardTitle
                                      .copyWith(color: scheme.onSurface),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$elapsed · $total',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: NaghmText.monoMd.copyWith(
                                    color: scheme.secondary,
                                    letterSpacing: 0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          // زر التشغيل/الإيقاف بتدرّج الإجراءات.
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: ctrl.player.playOrPause,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: palette.action,
                                boxShadow: [
                                  BoxShadow(
                                    color: NaghmColors.violetDeep
                                        .withValues(alpha: 0.4),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Icon(
                                playing
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 20,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: ctrl.player.next,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: scheme.surfaceContainerHigh,
                                border: Border.all(
                                  color: scheme.outlineVariant
                                      .withValues(alpha: 0.6),
                                ),
                              ),
                              child: Icon(
                                Icons.skip_next_rounded,
                                size: 20,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ),
      ),
    );
  }
}

/// تدرّج زر التشغيل الرئيسي: بنفسجي → بنفسجي فاتح → سماوي (to-tr).
const _kPlayGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [
    NaghmColors.violetDeep,
    NaghmColors.violet,
    NaghmColors.cyanDeep,
  ],
);

/// زر دائري موحّد لشريط الأدوات: سطح + حد خفيف زي التصميم.
class _CircleBtn extends StatelessWidget {
  const _CircleBtn({
    required this.icon,
    required this.iconSize,
    required this.color,
    required this.onTap,
    this.size = 36,
  });

  final IconData icon;
  final double iconSize;
  final Color color;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        hoverColor: scheme.surfaceContainerHigh,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.surfaceContainer,
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          child: Icon(icon, size: iconSize, color: color),
        ),
      ),
    );
  }
}

/// زر نقل في الشبكة الخماسية: rounded-xl بسطح وحدود خفيفة (h-12).
class _DeckBtn extends StatelessWidget {
  const _DeckBtn({
    required this.icon,
    required this.iconSize,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final double iconSize;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(NaghmRadii.lg),
        onTap: onTap,
        hoverColor: scheme.surfaceContainerHigh,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(NaghmRadii.lg),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Icon(icon, size: iconSize, color: color),
        ),
      ),
    );
  }
}

/// زر التشغيل الرئيسي: تدرّج + توهج بنفسجي + ارتفاع أطول (h-14 pill).
class _PlayBtn extends StatelessWidget {
  const _PlayBtn({required this.playing, required this.onTap});

  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: _kPlayGradient,
            boxShadow: [
              BoxShadow(
                color: NaghmColors.violet.withValues(alpha: 0.45),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Icon(
            playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            size: 26,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class FullPlayerPage extends ConsumerStatefulWidget {
  const FullPlayerPage({super.key});

  @override
  ConsumerState<FullPlayerPage> createState() => _FullPlayerPageState();
}

class _FullPlayerPageState extends ConsumerState<FullPlayerPage> {
  static const _rates = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
  int _rateIndex = 2;

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(playerProvider);
    final item = ref.watch(currentItemProvider).value;
    final playing = ref.watch(playingProvider).value ?? false;
    final shuffle = ref.watch(shuffleProvider).value ?? false;
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(langProvider);
    final scheme = Theme.of(context).colorScheme;
    final palette = Theme.of(context).extension<NaghmPalette>()!;
    final dur = ref.watch(durationProvider).value ?? Duration.zero;
    final isFav = item != null &&
        ref.watch(favoritesProvider.select((f) => f.contains(favKey(item))));
    final isVideo = item?.isVideo ?? false;
    final langTarget = lang == AppLang.ar ? 'EN' : 'AR';

    // فهرس التراك الحالي في القائمة + التالي لـ Up Next.
    final qIdx = ctrl.player.state.playlist.index;
    final nextItem =
        (qIdx + 1 < ctrl.queue.length) ? ctrl.queue[qIdx + 1] : null;

    return Rtl(
      child: Scaffold(
        body: GlassBackground(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                NaghmSpacing.pageMargin,
                8,
                NaghmSpacing.pageMargin,
                12,
              ),
              child: Column(
                children: [
                  // ── الشريط العلوي (Always LTR): رجوع + NAGHM // 01 + لغة + مفضلة ──
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Container(
                      padding: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: scheme.outlineVariant
                                .withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          _CircleBtn(
                            icon: Icons.chevron_left_rounded,
                            iconSize: 22,
                            color: scheme.onSurface,
                            onTap: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'NAGHM',
                            style: NaghmText.labelLg.copyWith(
                              fontFamily: NaghmFonts.display,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '// ${(qIdx + 1).clamp(0, 99).toString().padLeft(2, '0')}',
                            style: NaghmText.monoMd
                                .copyWith(color: scheme.secondary),
                          ),
                          const Spacer(),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius:
                                  BorderRadius.circular(NaghmRadii.pill),
                              onTap: () =>
                                  ref.read(langProvider.notifier).toggle(),
                              hoverColor: scheme.surfaceContainerHigh,
                              child: Container(
                                height: 36,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainer,
                                  borderRadius:
                                      BorderRadius.circular(NaghmRadii.pill),
                                  border: Border.all(
                                    color: scheme.outlineVariant
                                        .withValues(alpha: 0.7),
                                  ),
                                ),
                                child: Text(
                                  langTarget,
                                  style: NaghmText.monoMd.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    letterSpacing: 0,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          _CircleBtn(
                            icon: isFav
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            iconSize: 18,
                            color: scheme.tertiary,
                            onTap: item == null
                                ? () {}
                                : () => ref
                                    .read(favoritesProvider.notifier)
                                    .toggle(item),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // ── المحتوى ──
                  Expanded(
                    child: Column(
                      children: [
                        if (isVideo)
                          Expanded(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 6),
                              child: ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(NaghmRadii.lg),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(
                                        NaghmRadii.lg),
                                    border: Border.all(
                                      color: scheme.outlineVariant
                                          .withValues(alpha: 0.6),
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                        NaghmRadii.lg),
                                    child: Video(
                                      controller: ctrl.video,
                                      controls: NoVideoControls,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          )
                        else if (item != null)
                          Expanded(
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 340,
                                  maxHeight: 400,
                                ),
                                child: _artworkFrame(
                                    item, s, palette, scheme),
                              ),
                            ),
                          )
                        else
                          const Expanded(child: SizedBox.shrink()),
                        const SizedBox(height: 12),
                        // ── هوية التراك + حبة المدة ──
                        if (item != null) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: NaghmText.headlineMd
                                          .copyWith(color: scheme.onSurface),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.folder.isEmpty
                                          ? s.t(
                                              'الملفات الرئيسية',
                                              'Main files')
                                          : item.folder,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: NaghmText.monoMd.copyWith(
                                        color: scheme.onSurfaceVariant,
                                        letterSpacing:
                                            s.ar ? 0 : null,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainer,
                                  borderRadius: BorderRadius.circular(
                                      NaghmRadii.pill),
                                  border: Border.all(
                                    color: scheme.outlineVariant
                                        .withValues(alpha: 0.7),
                                  ),
                                ),
                                child: Text(
                                  formatDuration(dur),
                                  style: NaghmText.monoMd
                                      .copyWith(color: scheme.secondary),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                        ],
                        // ── السكروبر والنقل (Always LTR) ──
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Column(
                            children: [
                              // كارت السكروبر
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainer,
                                  borderRadius: BorderRadius.circular(
                                      NaghmRadii.xl),
                                  border: Border.all(
                                    color: scheme.outlineVariant
                                        .withValues(alpha: 0.6),
                                  ),
                                ),
                                child: const _SeekBody(),
                              ),
                              const SizedBox(height: 12),
                              // الشبكة الخماسية
                              Row(
                                crossAxisAlignment:
                                    CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    child: _DeckBtn(
                                      icon: Icons.skip_previous_rounded,
                                      iconSize: 22,
                                      color: scheme.onSurface,
                                      onTap: ctrl.player.previous,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _DeckBtn(
                                      icon: Icons.replay_10_rounded,
                                      iconSize: 20,
                                      color: scheme.onSurfaceVariant,
                                      onTap: () => ctrl.player.seek(
                                        ctrl.player.state.position -
                                            const Duration(seconds: 10),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _PlayBtn(
                                      playing: playing,
                                      onTap: ctrl.player.playOrPause,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _DeckBtn(
                                      icon: Icons.forward_10_rounded,
                                      iconSize: 20,
                                      color: scheme.onSurfaceVariant,
                                      onTap: () => ctrl.player.seek(
                                        ctrl.player.state.position +
                                            const Duration(seconds: 10),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _DeckBtn(
                                      icon: Icons.skip_next_rounded,
                                      iconSize: 22,
                                      color: scheme.onSurface,
                                      onTap: ctrl.player.next,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              // حبّات SHUFFLE / RATE
                              Row(
                                children: [
                                  Expanded(
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        borderRadius:
                                            BorderRadius.circular(
                                                NaghmRadii.pill),
                                        hoverColor:
                                            scheme.surfaceContainerHigh,
                                        onTap: () => ctrl.player
                                            .setShuffle(!shuffle),
                                        child: Container(
                                          height: 40,
                                          padding:
                                              const EdgeInsets.symmetric(
                                                  horizontal: 14),
                                          decoration: BoxDecoration(
                                            color: scheme.surfaceContainer,
                                            borderRadius:
                                                BorderRadius.circular(
                                                    NaghmRadii.pill),
                                            border: Border.all(
                                              color: scheme.outlineVariant
                                                  .withValues(alpha: 0.6),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Text(
                                                s.t('عشوائي', 'SHUFFLE'),
                                                style:
                                                    NaghmText.monoMd
                                                        .copyWith(
                                                  color: shuffle
                                                      ? scheme.onSurface
                                                      : scheme
                                                          .onSurfaceVariant,
                                                  letterSpacing:
                                                      s.ar ? 0 : null,
                                                ),
                                              ),
                                              const Spacer(),
                                              Container(
                                                width: 8,
                                                height: 8,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: shuffle
                                                      ? NaghmColors.violet
                                                      : scheme
                                                          .outlineVariant,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        borderRadius:
                                            BorderRadius.circular(
                                                NaghmRadii.pill),
                                        hoverColor:
                                            scheme.surfaceContainerHigh,
                                        onTap: () => setState(() {
                                          _rateIndex =
                                              (_rateIndex + 1) %
                                                  _rates.length;
                                          ctrl.player
                                              .setRate(_rates[_rateIndex]);
                                        }),
                                        child: Container(
                                          height: 40,
                                          padding:
                                              const EdgeInsets.symmetric(
                                                  horizontal: 14),
                                          decoration: BoxDecoration(
                                            color: scheme.surfaceContainer,
                                            borderRadius:
                                                BorderRadius.circular(
                                                    NaghmRadii.pill),
                                            border: Border.all(
                                              color: scheme.outlineVariant
                                                  .withValues(alpha: 0.6),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Text(
                                                s.t('السرعة', 'RATE'),
                                                style:
                                                    NaghmText.monoMd
                                                        .copyWith(
                                                  color: scheme
                                                      .onSurfaceVariant,
                                                  letterSpacing:
                                                      s.ar ? 0 : null,
                                                ),
                                              ),
                                              const Spacer(),
                                              Text(
                                                '${_rates[_rateIndex]}x',
                                                style:
                                                    NaghmText.monoMd
                                                        .copyWith(
                                                  color: scheme.secondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        // ── Up Next ──
                        if (nextItem != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainer,
                              borderRadius:
                                  BorderRadius.circular(NaghmRadii.xl),
                              border: Border.all(
                                color: scheme.outlineVariant
                                    .withValues(alpha: 0.6),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${s.t('التالي', 'NEXT')} · ${nextItem.ext.toUpperCase()}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: NaghmText.monoMd.copyWith(
                                          color: scheme.secondary,
                                          letterSpacing: s.ar ? 0 : null,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        nextItem.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: NaghmText.bodyMd.copyWith(
                                          fontFamily:
                                              NaghmFonts.display,
                                          fontWeight: FontWeight.w600,
                                          color: scheme.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.queue_music_rounded,
                                  size: 20,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// إطار الأ artwork المضيء من التصميم: تدرّج خماسي + حد بنفسجي +
  /// شريط مواصفات mono تحت الصورة (الصيغة · الحجم … محلي).
  Widget _artworkFrame(
    MediaItem item,
    S s,
    NaghmPalette palette,
    ColorScheme scheme,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: palette.artworkFrame,
        borderRadius: BorderRadius.circular(NaghmRadii.xl),
        border: Border.all(
          color: NaghmColors.violet.withValues(alpha: 0.45),
        ),
        boxShadow: [
          BoxShadow(
            color: NaghmColors.violet.withValues(alpha: 0.18),
            blurRadius: 36,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(NaghmRadii.md),
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (context, bc) => Artwork(
                    path: item.path,
                    size: bc.maxWidth,
                    radius: NaghmRadii.md,
                    iconSize: bc.maxWidth * 0.32,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            // شريط المواصفات التقنية
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [NaghmColors.violet, NaghmColors.cyan],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${item.ext.toUpperCase()} · ${formatSize(item.size)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NaghmText.monoMd
                        .copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  s.t('محلي', 'LOCAL'),
                  style:
                      NaghmText.monoMd.copyWith(color: scheme.secondary),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// الشريط والأوقات لوحدهم عشان تحديث الموضع (كل أجزاء من الثانية) ما
/// يعيدش بناء باقي الصفحة — وكمان السكروبر دايماً LTR بتصميمه
/// (مسار بالتدرّج الثلاثي + مقبض أبيض بإطار سماوي).
class _SeekBody extends ConsumerStatefulWidget {
  const _SeekBody();

  @override
  ConsumerState<_SeekBody> createState() => _SeekBodyState();
}

class _SeekBodyState extends ConsumerState<_SeekBody> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(playerProvider);
    final s = ref.watch(stringsProvider);
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final dur = ref.watch(durationProvider).value ?? Duration.zero;
    final scheme = Theme.of(context).colorScheme;
    final palette = Theme.of(context).extension<NaghmPalette>()!;

    final max = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
    final value =
        (_drag ?? pos.inMilliseconds.toDouble()).clamp(0.0, max).toDouble();
    final shown = Duration(milliseconds: value.round());
    final double frac = max > 0 ? (value / max).clamp(0.0, 1.0).toDouble() : 0.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // صف الأوقات: الحالي — TIME — الإجمالي
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              formatDuration(shown),
              style: NaghmText.monoMd.copyWith(
                color: scheme.secondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              s.t('الوقت', 'TIME'),
              style: NaghmText.monoMd.copyWith(
                color: scheme.onSurfaceVariant,
                letterSpacing: s.ar ? 0 : 1.2,
              ),
            ),
            Text(
              formatDuration(dur),
              style:
                  NaghmText.monoMd.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            void seekAt(double dx) {
              final double f = (dx / w).clamp(0.0, 1.0).toDouble();
              setState(() => _drag = f * max);
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) {
                final double f =
                    (d.localPosition.dx / w).clamp(0.0, 1.0).toDouble();
                ctrl.player
                    .seek(Duration(milliseconds: (f * max).round()));
              },
              onHorizontalDragStart: (d) => seekAt(d.localPosition.dx),
              onHorizontalDragUpdate: (d) => seekAt(d.localPosition.dx),
              onHorizontalDragEnd: (_) {
                final ms = (_drag ?? 0).round();
                setState(() => _drag = null);
                ctrl.player.seek(Duration(milliseconds: ms));
              },
              onHorizontalDragCancel: () => setState(() => _drag = null),
              child: SizedBox(
                height: 20,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // المسار السفلي
                    Positioned.fill(
                      child: Center(
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: palette.progressTrack,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                    // التقدّم بتدرّج الهوية الثلاثي (من الشمال)
                    Positioned.fill(
                      child: Center(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: frac,
                            child: Container(
                              height: 6,
                              decoration: BoxDecoration(
                                gradient: palette.accent,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // المقبض الأبيض بإطار سماوي
                    Positioned(
                      left: (w - 16) * frac,
                      top: 2,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          border: Border.all(
                            color: NaghmColors.cyan,
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: NaghmColors.cyan
                                  .withValues(alpha: 0.35),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

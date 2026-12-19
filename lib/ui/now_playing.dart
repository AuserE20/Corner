import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit_video/media_kit_video.dart';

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
    final isFav = item != null &&
        ref.watch(favoritesProvider.select((f) => f.contains(favKey(item))));

    return Rtl(child: Scaffold(
      body: GlassBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // الرجوع دايماً على الشمال (زي iOS وسحب الحافة)، والعنوان بيتبع اتجاه اللغة
                Row(
                  textDirection: TextDirection.ltr,
                  children: [
                    GlassIconButton(
                      icon: Icons.chevron_left_rounded,
                      size: 46,
                      iconSize: 30,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 10),
                    if (item != null) ...[
                      GlassIconButton(
                        icon: isFav
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 46,
                        tint: isFav ? Theme.of(context).colorScheme.tertiary : null,
                        onPressed: () =>
                            ref.read(favoritesProvider.notifier).toggle(item),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Text(
                        item?.name ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: (item?.isVideo ?? false)
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Video(
                            controller: ctrl.video,
                            controls: NoVideoControls,
                          ),
                        )
                      : (item == null
                          ? const SizedBox.shrink()
                          : Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 340,
                                  maxHeight: 340,
                                ),
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(36),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black54,
                                          blurRadius: 40,
                                          offset: Offset(0, 20),
                                        ),
                                      ],
                                    ),
                                    child: LayoutBuilder(
                                      builder: (context, bc) => Artwork(
                                        path: item.path,
                                        size: bc.maxWidth,
                                        radius: 36,
                                        iconSize: bc.maxWidth * 0.35,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            )),
                ),
                const SizedBox(height: 16),
                // الشريط والأزرار دايماً LTR: السابق شمال والتالي يمين، والتقدّم من الشمال لليمين.
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Column(
                    children: [
                      const Glass(
                        radius: 28,
                        padding: EdgeInsets.fromLTRB(12, 6, 12, 12),
                        child: _SeekBody(),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          GlassIconButton(
                            icon: Icons.skip_previous_rounded,
                            size: 54,
                            iconSize: 30,
                            onPressed: ctrl.player.previous,
                          ),
                          GlassIconButton(
                            icon: Icons.replay_10_rounded,
                            size: 54,
                            iconSize: 28,
                            onPressed: () => ctrl.player.seek(
                              ctrl.player.state.position -
                                  const Duration(seconds: 10),
                            ),
                          ),
                          GlassIconButton(
                            icon: playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 76,
                            iconSize: 42,
                            tint: NaghmColors.violet,
                            onPressed: ctrl.player.playOrPause,
                          ),
                          GlassIconButton(
                            icon: Icons.forward_10_rounded,
                            size: 54,
                            iconSize: 28,
                            onPressed: () => ctrl.player.seek(
                              ctrl.player.state.position +
                                  const Duration(seconds: 10),
                            ),
                          ),
                          GlassIconButton(
                            icon: Icons.skip_next_rounded,
                            size: 54,
                            iconSize: 30,
                            onPressed: ctrl.player.next,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          GlassIconButton(
                            icon: Icons.shuffle_rounded,
                            size: 46,
                            iconSize: 22,
                            tint: shuffle ? NaghmColors.violet : null,
                            onPressed: () => ctrl.player.setShuffle(!shuffle),
                          ),
                          const SizedBox(width: 14),
                          GestureDetector(
                            onTap: () {
                              setState(() =>
                                  _rateIndex = (_rateIndex + 1) % _rates.length);
                              ctrl.player.setRate(_rates[_rateIndex]);
                            },
                            child: Glass(
                              interactive: true,
                              radius: 20,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 10),
                              child: Text(
                                '${s.t('السرعة', 'Speed')} ${_rates[_rateIndex]}x',
                                style: TextStyle(
                                  color: context.fg,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ));
  }
}


/// الشريط والأوقات لوحدهم عشان تحديث الموضع (كل أجزاء من الثانية) ما يعيدش بناء
/// باقي الصفحة والزجاج النيتيف، وده كان من أسباب الرعشة.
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
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final dur = ref.watch(durationProvider).value ?? Duration.zero;

    final max = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
    final value =
        (_drag ?? pos.inMilliseconds.toDouble()).clamp(0.0, max).toDouble();
    final shown = Duration(milliseconds: value.round());

    return Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: SliderComponentShape.noOverlay,
            activeTrackColor: context.fg,
            inactiveTrackColor: context.fg24,
            thumbColor: context.fg,
          ),
          child: Slider(
            value: value,
            min: 0,
            max: max,
            onChanged: (v) => setState(() => _drag = v),
            onChangeEnd: (v) {
              ctrl.player.seek(Duration(milliseconds: v.round()));
              setState(() => _drag = null);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(formatDuration(shown),
                  style: TextStyle(fontSize: 12, color: context.fg70)),
              Text(formatDuration(dur),
                  style: TextStyle(fontSize: 12, color: context.fg70)),
            ],
          ),
        ),
      ],
    );
  }
}

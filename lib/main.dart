import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:permission_handler/permission_handler.dart';

import 'services/audio_handler.dart';
import 'state/providers.dart';
import 'ui/library_page.dart';
import 'ui/theme/naghm_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  // حركة الزجاج (ضغط/سحب/ارتداد) أقوى شوية من الافتراضي، قريبة من تطبيقات النظام.
  // الشفافية نفسها (شفاف/ملوّن) بتيجي من إعدادات النظام ومش بنتحكم فيها من التطبيق.

  // صلاحية قراءة الموسيقى من الموبايل (أندرويد 13+ بيطلب audio، الأقدم storage).
  if (Platform.isAndroid) {
    try {
      final audio = await Permission.audio.request();
      if (!audio.isGranted) {
        await Permission.storage.request();
      }
    } catch (_) {}
  }

  final controller = PlayerController();

  // Control Center / شاشة القفل (مش متاح على Windows، فبنتخطاه هناك).
  if (Platform.isIOS || Platform.isAndroid || Platform.isMacOS) {
    final session = await AudioSession.instance;
    await session.configure(AudioSessionConfiguration.music());
    await AudioService.init(
      builder: () => NaghmAudioHandler(controller),
      config: AudioServiceConfig(
        androidNotificationChannelId: 'com.korner.music.audio',
        androidNotificationChannelName: 'Naghm',
      ),
    );
  }

  runApp(
    ProviderScope(
      overrides: [playerProvider.overrideWithValue(controller)],
      child: const NaghmApp(),
    ),
  );
}

/// ثيم التطبيق من نظام تصميم Naghm (Electric Aura) — الألوان والخطوط
/// والمسافات كلها في ui/theme/naghm_theme.dart.
ThemeData _theme(Brightness b) => naghmTheme(b).copyWith(
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.iOS: _NoParallaxTransitions(),
        TargetPlatform.android: _NoParallaxTransitions(),
      }),
    );

/// نفس انتقال iOS (انزلاق + سحب من الحافة للرجوع) لكن من غير ما الصفحة اللي تحت تتحرك.
/// الصفحة اللي تحت فيها زجاج نيتيف (navbar والمشغّل)، وتحريكه مع كل frame هو سبب الرعشة.
class _NoParallaxTransitions extends PageTransitionsBuilder {
  const _NoParallaxTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return const CupertinoPageTransitionsBuilder().buildTransitions<T>(
      route,
      context,
      animation,
      const AlwaysStoppedAnimation<double>(0),
      child,
    );
  }
}

class NaghmApp extends ConsumerStatefulWidget {
  const NaghmApp({super.key});

  @override
  ConsumerState<NaghmApp> createState() => _NaghmAppState();
}

class _NaghmAppState extends ConsumerState<NaghmApp> {
  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(themeModeProvider);
    // أول ما المكتبة تتحمّل، نرجّع آخر أغنية كانت شغّالة
    ref.listen(libraryProvider, (_, next) {
      next.whenData((all) => ref.read(playerProvider).restore(all));
    });
    ref
        .read(libraryProvider)
        .whenData((all) => ref.read(playerProvider).restore(all));
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Naghm',
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: mode,
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const LibraryPage(),
    );
  }
}

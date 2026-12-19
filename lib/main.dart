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
      builder: () => KornerAudioHandler(controller),
      config: AudioServiceConfig(
        androidNotificationChannelId: 'com.korner.music.audio',
        androidNotificationChannelName: 'Corner',
      ),
    );
  }

  runApp(
    ProviderScope(
      overrides: [playerProvider.overrideWithValue(controller)],
      child: const KornerApp(),
    ),
  );
}

ThemeData _theme(Brightness b) {
  final dark = b == Brightness.dark;
  final bg = dark ? Colors.black : const Color(0xFFF2F2F7);
  return ThemeData(
    brightness: b,
    useMaterial3: true,
    colorScheme: dark
        ? const ColorScheme.dark(
            primary: Color(0xFF0A84FF),
            surface: Colors.black,
          )
        : const ColorScheme.light(
            primary: Color(0xFF0A84FF),
            surface: Color(0xFFF2F2F7),
          ),
    scaffoldBackgroundColor: bg,
    splashFactory: NoSplash.splashFactory,
    highlightColor: dark ? Colors.white10 : Colors.black12,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.iOS: _NoParallaxTransitions(),
      TargetPlatform.android: _NoParallaxTransitions(),
    }),
  );
}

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

class KornerApp extends ConsumerStatefulWidget {
  const KornerApp({super.key});

  @override
  ConsumerState<KornerApp> createState() => _KornerAppState();
}

class _KornerAppState extends ConsumerState<KornerApp> {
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
      title: 'Corner',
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

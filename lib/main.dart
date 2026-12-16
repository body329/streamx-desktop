import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/platform.dart';
import 'core/theme.dart';
import 'desktop/d_theme.dart';
import 'desktop/desk_login.dart';
import 'desktop/desk_shell.dart';
import 'package:window_manager/window_manager.dart';
import 'data/store.dart';
import 'screens/login_screen.dart';
import 'screens/shell.dart';
import 'state/app_state.dart';

Future<void> main() async {
  await runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    MediaKit.ensureInitialized();
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      debugPrint('FlutterError: ${details.exceptionAsString()}');
    };
    if (isDesktop) {
      await windowManager.ensureInitialized();
      const options = WindowOptions(
        size: Size(1360, 840),
        minimumSize: Size(960, 620),
        center: true,
        backgroundColor: D.canvas,
        title: 'StreamX',
      );
      await windowManager.waitUntilReadyToShow(options, () async {
        await windowManager.show();
        await windowManager.focus();
      });
    }
    final prefs = await SharedPreferences.getInstance();
    final state = AppState(Store(prefs));
    await state.init();
    runApp(ChangeNotifierProvider<AppState>.value(value: state, child: const StreamXApp()));
  }, (error, stack) => debugPrint('Uncaught: $error'));
}

class StreamXApp extends StatelessWidget {
  const StreamXApp({super.key});

  @override
  Widget build(BuildContext context) {
    final locale = context.select<AppState, Locale>((s) => s.locale);
    return MaterialApp(
      title: 'StreamX',
      debugShowCheckedModeBanner: false,
      theme: isDesktop ? buildDeskTheme() : buildTheme(),
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        // Keep layouts predictable when the system font size is cranked up.
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: mq.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.15)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const Gate(),
    );
  }
}

/// Chooses between the login screen and the main app, with a soft cross-fade.
class Gate extends StatelessWidget {
  const Gate({super.key});

  @override
  Widget build(BuildContext context) {
    final activeId = context.select<AppState, String?>((s) => s.active?.id);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      switchInCurve: Curves.easeOut,
      child: activeId == null
          ? (isDesktop ? const DeskLogin(key: ValueKey('login')) : const LoginScreen(key: ValueKey('login')))
          : (isDesktop ? DeskShell(key: ValueKey('shell-$activeId')) : Shell(key: ValueKey('shell-$activeId'))),
    );
  }
}

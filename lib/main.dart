import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lottie/lottie.dart';
import 'package:netflix/constant.dart';
import 'package:netflix/services/config_service.dart';
import 'package:netflix/views/pages/detail.dart';
import 'package:netflix/views/pages/embed_player.dart';
import 'package:netflix/views/pages/player.dart';
import 'package:netflix/views/pages/root.dart';
import 'package:netflix/views/pages/setup.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ConfigService.load();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Netflix',
      debugShowCheckedModeBanner: false,
      theme: themeData,
      home: ConfigService.isConfigured
          ? const SplashScreen()
          : const SetupPage(),
      getPages: [
        GetPage(name: '/root', page: () => const Root(), transition: Transition.cupertino),
        GetPage(name: '/detail', page: () => const Detail(), transition: Transition.cupertino),
        GetPage(name: '/player', page: () => const Player(), transition: Transition.cupertino),
        GetPage(name: '/setup', page: () => const SetupPage(), transition: Transition.cupertino),
        GetPage(name: '/embed', page: () => const EmbedPlayer(), transition: Transition.fadeIn),
      ],
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 3500), () => Get.offAndToNamed('/root'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      body: Center(
        child: Lottie.asset(
          animate: true,
          'assets/lottie.json',
          width: 200,
        ),
      ),
    );
  }
}

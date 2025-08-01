import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/exoskeleton_provider.dart';
import 'screens/scan_screen.dart';
import 'screens/control_screen.dart';
import 'utils/app_styles.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ExoskeletonProvider(),
      child: MaterialApp(
        title: '外骨骼控制系统',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          primaryColor: AppStyles.primaryColor,
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppStyles.primaryColor,
            primary: AppStyles.primaryColor,
            secondary: AppStyles.primaryColor,
            background: AppStyles.backgroundColor,
            surface: AppStyles.cardColor,
          ),
          scaffoldBackgroundColor: AppStyles.backgroundColor,
          cardTheme: CardThemeData(
            color: AppStyles.cardColor,
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: AppStyles.primaryColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: AppStyles.primaryColor,
            foregroundColor: Colors.white,
            elevation: 0,
            centerTitle: true,
          ),
          sliderTheme: SliderThemeData(
            activeTrackColor: AppStyles.primaryColor,
            inactiveTrackColor: AppStyles.primaryColor.withOpacity(0.3),
            thumbColor: AppStyles.primaryColor,
            overlayColor: AppStyles.primaryColor.withOpacity(0.2),
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10.0),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 20.0),
          ),
          switchTheme: SwitchThemeData(
            thumbColor: MaterialStateProperty.resolveWith<Color>((Set<MaterialState> states) {
              if (states.contains(MaterialState.disabled)) {
                return Colors.grey.shade400;
              }
              if (states.contains(MaterialState.selected)) {
                return AppStyles.primaryColor;
              }
              return Colors.grey;
            }),
            trackColor: MaterialStateProperty.resolveWith<Color>((Set<MaterialState> states) {
              if (states.contains(MaterialState.selected)) {
                return AppStyles.primaryColor.withOpacity(0.5);
              }
              return Colors.grey.shade300;
            }),
            trackOutlineColor: MaterialStateProperty.all(Colors.transparent),
            materialTapTargetSize: MaterialTapTargetSize.padded,
          ),
        ),
        initialRoute: '/',
        routes: {
          '/': (context) => const ScanScreen(),
          '/control': (context) => const ControlScreen(),
        },
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'settings.dart';
import 'pages/status_page.dart';
import 'pages/models_page.dart';
import 'pages/monitor_page.dart';
import 'pages/power_page.dart';
import 'pages/settings_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = SettingsStore.instance;
  await store.load();
  runApp(StrataRemoteApp(store: store));
}

class StrataRemoteApp extends StatelessWidget {
  const StrataRemoteApp({super.key, required this.store});

  final SettingsStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Strata 远程',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E7DD1), // 冰川蓝
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF6F9FC),
        cardTheme: const CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF6F9FC),
          elevation: 0,
        ),
      ),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _titles = ['状态', '模型', '监控', '电源', '设置'];
  static const _icons = [
    Icons.dashboard_outlined,
    Icons.memory_outlined,
    Icons.monitor_heart_outlined,
    Icons.power_outlined,
    Icons.settings_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const StatusPage(),
      const ModelsPage(),
      const MonitorPage(),
      const PowerPage(),
      const SettingsPage(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        centerTitle: false,
      ),
      body: pages[_index],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        type: BottomNavigationBarType.fixed,
        items: [
          for (var i = 0; i < 5; i++)
            BottomNavigationBarItem(icon: Icon(_icons[i]), label: _titles[i]),
        ],
      ),
    );
  }
}
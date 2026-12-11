import 'package:material_ui/material_ui.dart';

class WallyApp extends StatelessWidget {
  const WallyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Wally',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0E6F5C)),
      ),
      home: const Scaffold(
        body: Center(
          child: Text('Wally'),
        ),
      ),
    );
  }
}

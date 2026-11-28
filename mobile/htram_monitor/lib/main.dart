import 'package:flutter/material.dart';

void main() => runApp(const HtramApp());

class HtramApp extends StatelessWidget {
  const HtramApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'HTRAM Monitor',
        theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
        home: Scaffold(
          appBar: AppBar(title: const Text('HTRAM Monitor')),
          body: const SafeArea(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.sensors, size: 56),
                  SizedBox(height: 24),
                  Text('Honeywell HTRAM-V1-W',
                      style: TextStyle(fontSize: 24)),
                  SizedBox(height: 16),
                  Text('Включите Bluetooth на телефоне. Дважды нажмите '
                      'верхнюю кнопку датчика: значок Bluetooth должен мигать.'),
                  SizedBox(height: 24),
                  Text('Подключение ещё не реализовано. '
                      'Это стартовый экран проекта.'),
                ],
              ),
            ),
          ),
        ),
      );
}

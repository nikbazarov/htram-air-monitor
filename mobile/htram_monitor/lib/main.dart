import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/storage.dart';
import 'features/device/device_controller.dart';
import 'platform/desktop_bridge.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await Storage.open();
  final settings = AppSettings(storage);
  await settings.load();
  final device = DeviceController(storage: storage);
  await device.init();
  DesktopBridge(device: device, settings: settings, storage: storage).start();
  runApp(HtramApp(storage: storage, settings: settings, device: device));
}

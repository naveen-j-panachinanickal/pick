import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Apache 2.0 asks for the licence to travel with the model: it shows in
  // the app's licences page next to the Flutter packages.
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/models/SFACE_LICENSE.txt');
    yield LicenseEntryWithLineBreaks(['SFace face model (OpenCV Zoo)'], text);
  });
  runApp(const PickApp());
}

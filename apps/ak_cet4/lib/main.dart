import 'dart:async';

import 'package:flutter/widgets.dart';

import 'adapters/assets/flutter_paper_asset_source.dart';
import 'adapters/memory/in_memory_ports.dart';
import 'app/ak_cet4_app.dart';
import 'app/ak_cet4_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final AkCet4Controller controller = AkCet4Controller(
    FlutterPaperAssetSource(),
    InMemoryAppStoragePort(),
    InMemoryBiliAudioFetcherPort(),
    InMemoryAudioEnginePort(),
    InMemoryExportPort(),
  );
  unawaited(controller.initialize());
  runApp(AkCet4App(controller: controller));
}

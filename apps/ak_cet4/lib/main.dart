import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';

import 'adapters/assets/flutter_paper_asset_source.dart';
import 'adapters/audio/bili_audio_fetcher.dart';
import 'adapters/audio/media_kit_audio_engine.dart';
import 'adapters/export/platform_export.dart';
import 'adapters/storage/app_database.dart';
import 'adapters/storage/drift_app_storage_port.dart';
import 'app/ak_cet4_app.dart';
import 'app/ak_cet4_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  final AppDatabase database = await AppDatabase.openDefault();
  final DriftAppStoragePort storage = DriftAppStoragePort(database);
  final AkCet4Controller controller = AkCet4Controller(
    FlutterPaperAssetSource(),
    storage,
    BiliAudioFetcher(),
    MediaKitAudioEngine(),
    const PlatformExportPort(),
  );
  unawaited(controller.initialize());
  runApp(AkCet4App(controller: controller));
}

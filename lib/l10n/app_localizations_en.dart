// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get shellAppTitle => 'Plain & Simple Games';

  @override
  String get shellNoGames => 'The first game is on its way.';

  @override
  String get shellPromise =>
      'No ads. No tracking. No network. Your progress stays on this device.';

  @override
  String get shellInDevelopment => 'In development';
}

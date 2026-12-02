import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Adds the bundled font's licence to the licence page, which lists only the packages' own.
void registerFontLicence() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Nunito',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
}

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Registers the SIL Open Font Licence texts of the bundled UI and
/// Quran fonts so they appear in the app's licence page.
void registerQubaFontLicenses() {
  const fonts = [
    ('Cormorant Garamond', 'assets/fonts/OFL-CormorantGaramond.txt'),
    ('Noto Naskh Arabic', 'assets/fonts/OFL-NotoNaskhArabic.txt'),
    ('Scheherazade New', 'assets/fonts/OFL-ScheherazadeNew.txt'),
  ];
  LicenseRegistry.addLicense(() async* {
    for (final f in fonts) {
      try {
        final text = await rootBundle.loadString(f.$2);
        yield LicenseEntryWithLineBreaks([f.$1], text);
      } catch (_) {
        // Missing licence asset: skip rather than break the licence page.
      }
    }
  });
}

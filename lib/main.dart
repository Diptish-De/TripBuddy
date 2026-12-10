import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'core/supabase/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inter and Nunito ship inside the app (assets/google_fonts), so text looks
  // right even on the first launch without internet.
  LicenseRegistry.addLicense(() async* {
    for (final family in ['Inter', 'Nunito']) {
      final license = await rootBundle.loadString('assets/google_fonts/OFL-$family.txt');
      yield LicenseEntryWithLineBreaks([family], license);
    }
  });

  // Supabase settings are compiled in with --dart-define-from-file=.env.
  await SupabaseConfig.initialize();

  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  runApp(const ProviderScope(child: TripBuddyApp()));
}

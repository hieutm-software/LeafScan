import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'providers/library_provider.dart';
import 'providers/scan_session_provider.dart';
import 'screens/home_screen.dart';
import 'services/database_service.dart';
import 'services/file_storage_service.dart';
import 'services/pdf_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LeafScanApp());
}

class LeafScanApp extends StatelessWidget {
  const LeafScanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<DatabaseService>(
          create: (_) => DatabaseService(),
          dispose: (_, db) => db.close(),
        ),
        Provider<FileStorageService>(create: (_) => FileStorageService()),
        Provider<PdfService>(create: (_) => const PdfService()),
        ChangeNotifierProvider(
          create: (ctx) => LibraryProvider(
            db: ctx.read<DatabaseService>(),
            storage: ctx.read<FileStorageService>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (ctx) => ScanSessionProvider(
            db: ctx.read<DatabaseService>(),
            storage: ctx.read<FileStorageService>(),
          ),
        ),
      ],
      child: MaterialApp(
        title: 'LeafScan',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const HomeScreen(),
      ),
    );
  }
}

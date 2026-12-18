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
    final db = DatabaseService();
    final storage = FileStorageService();
    const pdfService = PdfService();

    return MultiProvider(
      providers: [
        Provider<DatabaseService>.value(value: db),
        Provider<FileStorageService>.value(value: storage),
        Provider<PdfService>.value(value: pdfService),
        ChangeNotifierProvider(
          create: (_) => LibraryProvider(db: db, storage: storage),
        ),
        ChangeNotifierProvider(
          create: (_) => ScanSessionProvider(db: db, storage: storage),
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

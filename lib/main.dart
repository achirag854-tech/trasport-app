import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:chiragtimepass/app.dart';
import 'package:chiragtimepass/core/config/app_config.dart';
import 'package:chiragtimepass/shared/repositories/demo_marketplace_repository.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';
import 'package:chiragtimepass/shared/repositories/supabase_marketplace_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final MarketplaceRepository repository;
  if (AppConfig.hasSupabaseCredentials) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
    );
    repository = SupabaseMarketplaceRepository(Supabase.instance.client);
  } else {
    final demoRepo = DemoMarketplaceRepository(enableLocalPersistence: true);
    await demoRepo.restoreFromLocalStorage();
    repository = demoRepo;
  }

  runApp(TransportMarketplaceApp(repository: repository));
}

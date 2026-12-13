import 'package:material_ui/material_ui.dart';
import 'package:chiragtimepass/shared/repositories/marketplace_repository.dart';

class RepositoryScope extends InheritedNotifier<MarketplaceRepository> {
  const RepositoryScope({
    super.key,
    required MarketplaceRepository repository,
    required super.child,
  }) : super(notifier: repository);

  static MarketplaceRepository of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<RepositoryScope>();
    assert(scope != null, 'RepositoryScope not found in widget tree.');
    return scope!.notifier!;
  }
}

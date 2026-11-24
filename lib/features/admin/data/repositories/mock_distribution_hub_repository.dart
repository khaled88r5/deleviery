import '../../../../core/network/api_result.dart';
import '../../domain/entities/distribution_hub.dart';
import '../../domain/repositories/distribution_hub_repository.dart';
import '../models/distribution_hub_model.dart';

class MockDistributionHubRepository implements DistributionHubRepository {
  DistributionHubModel _hub = DistributionHubModel(
    id: 'HUB-CENTRAL-01',
    name: 'Cairo Central Distribution Hub',
    latitude: 30.0444,
    longitude: 31.2357, // Downtown Tahrir Central Logistics Office
    address: '15 Tahrir Square, Central Logistics Depot, Cairo',
    isActive: true,
    defaultPickupHandlingMinutes: 10,
    createdAt: DateTime.now().subtract(const Duration(days: 30)),
    updatedAt: DateTime.now(),
  );

  final Duration simulatedDelay;

  MockDistributionHubRepository({this.simulatedDelay = const Duration(milliseconds: 20)});

  Future<void> _delay() async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }
  }

  @override
  Future<ApiResult<DistributionHub>> getActiveHub() async {
    await _delay();
    return Success(_hub);
  }

  @override
  Future<ApiResult<DistributionHub>> updateHub(DistributionHubModel hub) async {
    await _delay();
    _hub = hub.copyWith(updatedAt: DateTime.now());
    return Success(_hub);
  }
}

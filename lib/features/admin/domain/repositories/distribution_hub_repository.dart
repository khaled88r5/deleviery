import '../../../../core/network/api_result.dart';
import '../entities/distribution_hub.dart';
import '../../data/models/distribution_hub_model.dart';

abstract class DistributionHubRepository {
  Future<ApiResult<DistributionHub>> getActiveHub();
  Future<ApiResult<DistributionHub>> updateHub(DistributionHubModel hub);
}

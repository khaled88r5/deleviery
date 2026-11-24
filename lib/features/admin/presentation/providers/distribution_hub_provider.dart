import 'package:flutter/foundation.dart';
import '../../data/models/distribution_hub_model.dart';
import '../../domain/entities/distribution_hub.dart';
import '../../domain/repositories/distribution_hub_repository.dart';

class DistributionHubProvider extends ChangeNotifier {
  final DistributionHubRepository hubRepository;

  DistributionHub? _hub;
  bool _isLoading = false;
  String? _errorMessage;

  DistributionHubProvider({required this.hubRepository}) {
    loadHub();
  }

  DistributionHub? get hub => _hub;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadHub() async {
    _isLoading = true;
    notifyListeners();

    final result = await hubRepository.getActiveHub();
    result.fold(
      onSuccess: (data) {
        _hub = data;
        _errorMessage = null;
      },
      onError: (failure) {
        _errorMessage = failure.message;
      },
    );

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> updateHub({
    required String name,
    required double latitude,
    required double longitude,
    required String address,
    required int defaultPickupHandlingMinutes,
  }) async {
    _isLoading = true;
    notifyListeners();

    final model = DistributionHubModel(
      id: _hub?.id ?? 'HUB-CENTRAL-01',
      name: name,
      latitude: latitude,
      longitude: longitude,
      address: address,
      defaultPickupHandlingMinutes: defaultPickupHandlingMinutes,
      createdAt: _hub?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final result = await hubRepository.updateHub(model);
    bool success = false;
    result.fold(
      onSuccess: (updated) {
        _hub = updated;
        _errorMessage = null;
        success = true;
      },
      onError: (failure) {
        _errorMessage = failure.message;
        success = false;
      },
    );

    _isLoading = false;
    notifyListeners();
    return success;
  }
}

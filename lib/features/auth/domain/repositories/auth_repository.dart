import '../../../../core/network/api_result.dart';
import '../entities/user_entity.dart';

abstract class AuthRepository {
  Future<ApiResult<UserEntity>> getCurrentUser();
  Future<ApiResult<UserEntity>> login({
    required String email,
    required String password,
    required UserRole role,
    String? driverId,
  });
  Future<ApiResult<void>> logout();
  Future<List<UserEntity>> getAvailableMockAccounts();
}

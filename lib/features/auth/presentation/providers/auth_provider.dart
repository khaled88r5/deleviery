import 'package:flutter/foundation.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthProvider extends ChangeNotifier {
  final AuthRepository authRepository;

  UserEntity? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;
  List<UserEntity> _availableAccounts = [];

  AuthProvider({required this.authRepository}) {
    _init();
  }

  UserEntity? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isLoggedIn => _currentUser != null;
  bool get isAdmin => _currentUser?.isAdmin ?? false;
  bool get isDriver => _currentUser?.isDriver ?? false;
  List<UserEntity> get availableAccounts => _availableAccounts;

  Future<void> _init() async {
    _isLoading = true;
    notifyListeners();

    _availableAccounts = await authRepository.getAvailableMockAccounts();
    final result = await authRepository.getCurrentUser();
    result.fold(
      onSuccess: (user) => _currentUser = user,
      onError: (failure) => _errorMessage = failure.message,
    );

    _isLoading = false;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> login({
    required String email,
    required String password,
    required UserRole role,
    String? driverId,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final result = await authRepository.login(
      email: email,
      password: password,
      role: role,
      driverId: driverId,
    );

    bool success = false;
    result.fold(
      onSuccess: (u) {
        _currentUser = u;
        _errorMessage = null;
        success = true;
      },
      onError: (f) {
        _errorMessage = f.message;
        success = false;
      },
    );

    _isLoading = false;
    notifyListeners();
    return success;
  }

  Future<bool> switchAccount(UserEntity user) async {
    _isLoading = true;
    notifyListeners();

    final result = await authRepository.login(
      email: user.email,
      password: 'password',
      role: user.role,
      driverId: user.driverId,
    );

    bool success = false;
    result.fold(
      onSuccess: (u) {
        _currentUser = u;
        _errorMessage = null;
        success = true;
      },
      onError: (f) {
        _errorMessage = f.message;
        success = false;
      },
    );

    _isLoading = false;
    notifyListeners();
    return success;
  }

  Future<void> logout() async {
    await authRepository.logout();
    _currentUser = null;
    notifyListeners();
  }
}

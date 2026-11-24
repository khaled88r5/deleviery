import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_result.dart';
import '../../../drivers/domain/entities/driver_entity.dart';
import '../../../drivers/domain/repositories/driver_repository.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../models/user_model.dart';

class MockAuthRepository implements AuthRepository {
  UserModel? _currentUser;
  final Duration simulatedDelay;
  bool _isInitialized = false;

  static final List<UserModel> mockAccounts = [
    const UserModel(
      id: 'USR-ADMIN-1',
      name: 'Sarah Jenkins',
      email: 'admin@deliveryhub.com',
      phone: '+20 100 123 4567',
      role: UserRole.admin,
      avatarUrl: 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=150',
    ),
    const UserModel(
      id: 'USR-DRV-1',
      name: 'Ahmed Al-Masri',
      email: 'ahmed.driver@deliveryhub.com',
      phone: '+20 101 555 7890',
      role: UserRole.driver,
      driverId: 'DRV-101',
      avatarUrl: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=150',
    ),
    const UserModel(
      id: 'USR-DRV-2',
      name: 'Youssef Taha',
      email: 'youssef.driver@deliveryhub.com',
      phone: '+20 102 777 4321',
      role: UserRole.driver,
      driverId: 'DRV-102',
      avatarUrl: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=150',
    ),
    const UserModel(
      id: 'USR-DRV-3',
      name: 'Omar Khateeb',
      email: 'omar.driver@deliveryhub.com',
      phone: '+20 109 888 1234',
      role: UserRole.driver,
      driverId: 'DRV-104',
      avatarUrl: 'https://images.unsplash.com/photo-1472099645785-5658abf4ff4e?w=150',
    ),
    const UserModel(
      id: 'USR-DRV-4',
      name: 'Tarek Zaki',
      email: 'tarek.driver@deliveryhub.com',
      phone: '+20 106 444 9876',
      role: UserRole.driver,
      driverId: 'DRV-105',
      avatarUrl: 'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?w=150',
    ),
  ];

  MockAuthRepository({this.simulatedDelay = const Duration(milliseconds: 30)}) {
    _initPersistence();
  }

  Future<void> _initPersistence() async {
    if (_isInitialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUser = prefs.getString('saved_auth_user_v1');
      if (savedUser != null && savedUser.isNotEmpty) {
        final Map<String, dynamic> decoded = jsonDecode(savedUser);
        _currentUser = UserModel.fromJson(decoded);
      }
    } catch (e) {
      debugPrint('Error restoring saved auth session: $e');
    }
    _isInitialized = true;
  }

  Future<void> _delay() async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }
  }

  @override
  Future<ApiResult<UserEntity>> getCurrentUser() async {
    await _delay();
    if (!_isInitialized) {
      await _initPersistence();
    }
    if (_currentUser != null) {
      return Success(_currentUser!);
    }
    return const FailureResult(AuthFailure('No authenticated user'));
  }

  @override
  Future<ApiResult<UserEntity>> login({
    required String email,
    required String password,
    required UserRole role,
    String? driverId,
  }) async {
    await _delay();
    final cleanEmail = email.trim().toLowerCase();

    // 1. Try matching known mock accounts
    UserModel? match;
    for (final acc in mockAccounts) {
      if (driverId != null && acc.driverId?.toLowerCase() == driverId.toLowerCase()) {
        match = acc;
        break;
      }
      if (cleanEmail.isNotEmpty && acc.email.toLowerCase() == cleanEmail) {
        match = acc;
        break;
      }
    }

    // 2. Check in DriverRepository for dynamically created drivers
    if (match == null && role == UserRole.driver && sl.isRegistered<DriverRepository>()) {
      try {
        final driversRes = await sl<DriverRepository>().getDrivers();
        if (driversRes is Success<List<DriverEntity>>) {
          for (final d in driversRes.data) {
            final matchesId = driverId != null && d.id.toLowerCase() == driverId.toLowerCase();
            final matchesEmail = cleanEmail.isNotEmpty &&
                (d.email.toLowerCase() == cleanEmail || d.phone == cleanEmail || d.id.toLowerCase() == cleanEmail);
            if (matchesId || matchesEmail) {
              match = UserModel(
                id: 'USR-${d.id}',
                name: d.name,
                email: d.email.isNotEmpty ? d.email : '${d.id.toLowerCase()}@deliveryhub.com',
                phone: d.phone,
                role: UserRole.driver,
                driverId: d.id,
              );
              break;
            }
          }
        }
      } catch (e) {
        debugPrint('Error searching DriverRepository for login: $e');
      }
    }

    // 3. Fallbacks if not matched yet
    if (match == null) {
      if (role == UserRole.admin) {
        if (cleanEmail.contains('admin') || cleanEmail.isEmpty) {
          match = mockAccounts.first;
        } else {
          return const FailureResult(AuthFailure('البريد الإلكتروني أو كلمة المرور غير صحيحة لحساب الإدارة'));
        }
      } else {
        final resolvedId = driverId ?? (cleanEmail.startsWith('drv-') ? cleanEmail.toUpperCase() : null);
        if (resolvedId != null) {
          match = UserModel(
            id: 'USR-$resolvedId',
            name: 'كابتن $resolvedId',
            email: cleanEmail.isNotEmpty ? cleanEmail : '${resolvedId.toLowerCase()}@deliveryhub.com',
            phone: '+20 100 000 0000',
            role: UserRole.driver,
            driverId: resolvedId,
          );
        } else if (cleanEmail.contains('driver') || cleanEmail.isEmpty) {
          match = mockAccounts[1]; // default driver
        } else {
          return const FailureResult(AuthFailure('البريد الإلكتروني أو كود السائق غير مسجل في النظام'));
        }
      }
    }

    // Role enforcement: reject driver credentials in admin app & vice-versa
    if (match.role != role) {
      if (role == UserRole.admin) {
        return const FailureResult(AuthFailure('عذراً، هذا الحساب مخصص لمندوبي التوصيل فقط ولا يمتلك صلاحيات إدارة المكتب. يرجى استخدام تطبيق السائقين.'));
      } else {
        return const FailureResult(AuthFailure('عذراً، هذا الحساب مخصص للإدارة المركزية. يرجى استخدام تطبيق لوحة التحكم.'));
      }
    }

    _currentUser = match;

    // Persist login session across app restarts
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('saved_auth_user_v1', jsonEncode(match.toJson()));
    } catch (e) {
      debugPrint('Error persisting user session: $e');
    }

    return Success(_currentUser!);
  }

  @override
  Future<ApiResult<void>> logout() async {
    await _delay();
    _currentUser = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('saved_auth_user_v1');
    } catch (e) {
      debugPrint('Error clearing saved session on logout: $e');
    }
    return const Success(null);
  }

  @override
  Future<List<UserEntity>> getAvailableMockAccounts() async {
    return mockAccounts;
  }
}

import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_result.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../models/user_model.dart';

class FirebaseAuthRepository implements AuthRepository {
  final FirebaseAuth? _customAuth;
  final FirebaseFirestore? _customFirestore;
  UserModel? _currentUser;
  bool _isInitialized = false;

  FirebaseAuth get _auth => _customAuth ?? FirebaseAuth.instance;
  FirebaseFirestore get _firestore => _customFirestore ?? FirebaseFirestore.instance;
  bool get _hasFirebase => Firebase.apps.isNotEmpty;

  static const _driverEmailMap = {
    'DRV-101': 'ahmed.driver@deliveryhub.com',
    'DRV-102': 'youssef.driver@deliveryhub.com',
    'DRV-104': 'omar.driver@deliveryhub.com',
    'DRV-105': 'tarek.driver@deliveryhub.com',
  };

  FirebaseAuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _customAuth = auth,
        _customFirestore = firestore {
    _initPersistence();
  }

  Future<void> _initPersistence() async {
    if (_isInitialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('saved_auth_user_v1');
      if (saved != null && saved.isNotEmpty) {
        _currentUser = UserModel.fromJson(jsonDecode(saved) as Map<String, dynamic>);
      }
    } catch (e) {
      debugPrint('Error restoring saved user auth session: $e');
    }
    _isInitialized = true;
  }

  @override
  Future<ApiResult<UserEntity>> getCurrentUser() async {
    if (!_isInitialized) await _initPersistence();
    if (_currentUser != null) {
      return Success(_currentUser!);
    }
    if (_hasFirebase) {
      final fbUser = _auth.currentUser;
      if (fbUser != null && fbUser.email != null) {
        final user = await _fetchUserProfile(fbUser.email!);
        if (user != null) {
          _currentUser = user;
          return Success(user);
        }
      }
    }
    return const FailureResult(AuthFailure('لا يوجد مستخدم مسجل الدخول'));
  }

  Future<UserModel?> _fetchUserProfile(String email) async {
    try {
      final query = await _firestore
          .collection('users')
          .where('email', isEqualTo: email.toLowerCase())
          .limit(1)
          .get();
      if (query.docs.isNotEmpty) {
        final data = query.docs.first.data();
        return UserModel(
          id: data['id'] as String? ?? query.docs.first.id,
          name: data['name'] as String? ?? 'مستخدم',
          email: data['email'] as String? ?? email,
          phone: data['phone'] as String? ?? '',
          role: data['role'] == 'admin' ? UserRole.admin : UserRole.driver,
          driverId: data['driver_id'] as String?,
          avatarUrl: data['avatar_url'] as String?,
        );
      }
    } catch (e) {
      debugPrint('Error fetching user profile from Firestore: $e');
    }
    return null;
  }

  @override
  Future<ApiResult<UserEntity>> login({
    required String email,
    required String password,
    required UserRole role,
    String? driverId,
  }) async {
    String targetEmail = email.trim().toLowerCase();

    // 1. Resolve Driver ID to Email
    if (driverId != null && driverId.isNotEmpty) {
      final upperId = driverId.toUpperCase();
      targetEmail = _driverEmailMap[upperId] ?? '${upperId.toLowerCase()}@deliveryhub.com';
    } else if (targetEmail.toUpperCase().startsWith('DRV-')) {
      final upperId = targetEmail.toUpperCase();
      targetEmail = _driverEmailMap[upperId] ?? '${upperId.toLowerCase()}@deliveryhub.com';
    }

    if (targetEmail.isEmpty) {
      if (role == UserRole.admin) {
        targetEmail = 'admin@deliveryhub.com';
      } else {
        targetEmail = 'ahmed.driver@deliveryhub.com';
      }
    }

    if (!_hasFirebase) {
      final accounts = await getAvailableMockAccounts();
      final match = accounts.firstWhere(
        (a) => a.role == role,
        orElse: () => accounts.first,
      );
      _currentUser = match as UserModel;
      return Success(_currentUser!);
    }

    try {
      // 2. Authenticate against Firebase Authentication
      final cred = await _auth.signInWithEmailAndPassword(
        email: targetEmail,
        password: password.isNotEmpty ? password : '123456',
      );

      final fbEmail = cred.user?.email ?? targetEmail;
      var profile = await _fetchUserProfile(fbEmail);

      profile ??= UserModel(
        id: cred.user?.uid ?? 'USR-$targetEmail',
        name: role == UserRole.admin ? 'Sarah Jenkins' : 'كابتن ${driverId ?? "المندوب"}',
        email: fbEmail,
        phone: '+20 100 000 0000',
        role: role,
        driverId: driverId ?? (role == UserRole.driver ? 'DRV-101' : null),
      );

      // Role check
      if (profile.role != role) {
        await _auth.signOut();
        if (role == UserRole.admin) {
          return const FailureResult(AuthFailure('عذراً، هذا الحساب مخصص لمندوبي التوصيل فقط ولا يمتلك صلاحيات إدارة المكتب.'));
        } else {
          return const FailureResult(AuthFailure('عذراً، هذا الحساب مخصص للإدارة المركزية. يرجى استخدام تطبيق لوحة التحكم.'));
        }
      }

      _currentUser = profile;

      // Persist session
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('saved_auth_user_v1', jsonEncode(profile.toJson()));

      return Success(profile);
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseAuthException during login: ${e.code} - ${e.message}');
      String msg = 'فشل تسجيل الدخول';
      if (e.code == 'user-not-found') {
        msg = 'البريد الإلكتروني أو كود السائق غير مسجل في Firebase';
      } else if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        msg = 'كلمة المرور غير صحيحة';
      } else if (e.code == 'network-request-failed') {
        msg = 'تعذر الاتصال بـ Firebase، يرجى فحص الاتصال بالإنترنت';
      }
      return FailureResult(AuthFailure(msg));
    } catch (e) {
      debugPrint('Unexpected error in login: $e');
      return FailureResult(AuthFailure('حدث خطأ أثناء تسجيل الدخول: $e'));
    }
  }

  @override
  Future<ApiResult<void>> logout() async {
    if (_hasFirebase) {
      try {
        await _auth.signOut();
      } catch (e) {
        debugPrint('Error signing out from FirebaseAuth: $e');
      }
    }
    _currentUser = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('saved_auth_user_v1');
    } catch (e) {
      debugPrint('Error clearing saved auth session: $e');
    }
    return const Success(null);
  }

  @override
  Future<List<UserEntity>> getAvailableMockAccounts() async {
    return [
      const UserModel(
        id: 'USR-ADMIN-1',
        name: 'Sarah Jenkins',
        email: 'admin@deliveryhub.com',
        phone: '+20 100 123 4567',
        role: UserRole.admin,
      ),
      const UserModel(
        id: 'USR-DRV-1',
        name: 'Ahmed Al-Masri',
        email: 'ahmed.driver@deliveryhub.com',
        phone: '+20 101 555 7890',
        role: UserRole.driver,
        driverId: 'DRV-101',
      ),
      const UserModel(
        id: 'USR-DRV-2',
        name: 'Youssef Taha',
        email: 'youssef.driver@deliveryhub.com',
        phone: '+20 102 777 4321',
        role: UserRole.driver,
        driverId: 'DRV-102',
      ),
      const UserModel(
        id: 'USR-DRV-3',
        name: 'Omar Khateeb',
        email: 'omar.driver@deliveryhub.com',
        phone: '+20 109 888 1234',
        role: UserRole.driver,
        driverId: 'DRV-104',
      ),
      const UserModel(
        id: 'USR-DRV-4',
        name: 'Tarek Zaki',
        email: 'tarek.driver@deliveryhub.com',
        phone: '+20 106 444 9876',
        role: UserRole.driver,
        driverId: 'DRV-105',
      ),
    ];
  }
}

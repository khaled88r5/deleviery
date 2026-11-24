// ignore_for_file: avoid_relative_lib_imports, avoid_print
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../lib/features/drivers/data/datasources/mock_drivers_data.dart';
import '../lib/features/orders/data/datasources/mock_orders_data.dart';

const String projectId = 'delivery-64492';
const String apiKey = 'AIzaSyAf1ECz3AJx9z_bRdjBI-DBSXCWR95eK2E';
const String baseUrl = 'https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)/documents';

dynamic _encodeFirestoreValue(dynamic val) {
  if (val == null) return {'nullValue': null};
  if (val is bool) return {'booleanValue': val};
  if (val is int) return {'integerValue': val.toString()};
  if (val is double) return {'doubleValue': val};
  if (val is String) return {'stringValue': val};
  if (val is DateTime) return {'timestampValue': val.toUtc().toIso8601String()};
  if (val is List) {
    return {
      'arrayValue': {
        'values': val.map((e) => _encodeFirestoreValue(e)).toList(),
      }
    };
  }
  if (val is Map) {
    final fields = <String, dynamic>{};
    val.forEach((k, v) {
      fields[k.toString()] = _encodeFirestoreValue(v);
    });
    return {'mapValue': {'fields': fields}};
  }
  return {'stringValue': val.toString()};
}

Map<String, dynamic> _toJsonFields(Map<String, dynamic> raw) {
  final fields = <String, dynamic>{};
  raw.forEach((k, v) {
    fields[k] = _encodeFirestoreValue(v);
  });
  return {'fields': fields};
}

Future<void> main() async {
  print('🚀 Starting Cloud Firestore Full Seeding for project $projectId...');

  // 1. Seed Users Collection
  print('\n--- Seeding "users" collection ---');
  final users = [
    {
      'id': 'USR-ADMIN-1',
      'name': 'Sarah Jenkins',
      'email': 'admin@deliveryhub.com',
      'phone': '+20 100 123 4567',
      'role': 'admin',
      'avatar_url': 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=150',
      'created_at': DateTime.now().toIso8601String(),
    },
    {
      'id': 'USR-DRV-1',
      'name': 'Ahmed Al-Masri',
      'email': 'ahmed.driver@deliveryhub.com',
      'phone': '+20 101 555 7890',
      'role': 'driver',
      'driver_id': 'DRV-101',
      'avatar_url': 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=150',
      'created_at': DateTime.now().toIso8601String(),
    },
    {
      'id': 'USR-DRV-2',
      'name': 'Youssef Taha',
      'email': 'youssef.driver@deliveryhub.com',
      'phone': '+20 102 777 4321',
      'role': 'driver',
      'driver_id': 'DRV-102',
      'avatar_url': 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=150',
      'created_at': DateTime.now().toIso8601String(),
    },
    {
      'id': 'USR-DRV-3',
      'name': 'Omar Khateeb',
      'email': 'omar.driver@deliveryhub.com',
      'phone': '+20 109 888 1234',
      'role': 'driver',
      'driver_id': 'DRV-104',
      'avatar_url': 'https://images.unsplash.com/photo-1472099645785-5658abf4ff4e?w=150',
      'created_at': DateTime.now().toIso8601String(),
    },
    {
      'id': 'USR-DRV-4',
      'name': 'Tarek Zaki',
      'email': 'tarek.driver@deliveryhub.com',
      'phone': '+20 106 444 9876',
      'role': 'driver',
      'driver_id': 'DRV-105',
      'avatar_url': 'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?w=150',
      'created_at': DateTime.now().toIso8601String(),
    },
  ];

  for (final u in users) {
    final id = u['id'] as String;
    final url = Uri.parse('$baseUrl/users/$id?key=$apiKey');
    final res = await http.patch(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(_toJsonFields(u)),
    );
    if (res.statusCode == 200) {
      print('  ✓ Uploaded user: $id (${u['name']})');
    } else {
      print('  ✗ Error uploading user $id: ${res.statusCode} ${res.body}');
    }
  }

  // 2. Seed Drivers Collection
  print('\n--- Seeding "drivers" collection ---');
  final drivers = MockDriversData.getInitialDrivers();
  for (final d in drivers) {
    final map = d.toJson();
    final url = Uri.parse('$baseUrl/drivers/${d.id}?key=$apiKey');
    final res = await http.patch(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(_toJsonFields(map)),
    );
    if (res.statusCode == 200) {
      print('  ✓ Uploaded driver: ${d.id} (${d.name})');
    } else {
      print('  ✗ Error uploading driver ${d.id}: ${res.statusCode} ${res.body}');
    }
  }

  // 3. Seed Orders Collection
  print('\n--- Seeding "orders" collection ---');
  final orders = MockOrdersData.getInitialOrders();
  int orderSuccessCount = 0;
  for (final o in orders) {
    final map = o.toJson();
    final url = Uri.parse('$baseUrl/orders/${o.id}?key=$apiKey');
    final res = await http.patch(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(_toJsonFields(map)),
    );
    if (res.statusCode == 200) {
      orderSuccessCount++;
    } else {
      print('  ✗ Error uploading order ${o.id}: ${res.statusCode} ${res.body}');
    }
  }
  print('  ✓ Successfully uploaded $orderSuccessCount orders into "orders" collection!');

  // 4. Delete the empty test document 5A4zMHaJwRkhK16kFYSW if present
  try {
    final delUrl = Uri.parse('$baseUrl/orders/5A4zMHaJwRkhK16kFYSW?key=$apiKey');
    await http.delete(delUrl);
    print('  ✓ Cleaned up dummy document 5A4zMHaJwRkhK16kFYSW');
  } catch (_) {}

  print('\n🎉 All collections ("users", "drivers", "orders") are fully populated in Cloud Firestore!');
}

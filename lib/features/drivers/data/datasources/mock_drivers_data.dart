import '../models/driver_model.dart';
import '../../domain/entities/driver_entity.dart';

class MockDriversData {
  static List<DriverModel> getInitialDrivers() {
    return [
      DriverModel(
        id: 'DRV-101',
        name: 'Ahmed Al-Masri',
        phone: '+20 101 555 7890',
        email: 'ahmed.driver@deliveryhub.com',
        vehicleType: 'Motorcycle (Yamaha 150cc)',
        licensePlate: 'CA-8924',
        status: DriverStatus.onShift,
        currentLatitude: 30.0385,
        currentLongitude: 31.2115, // Dokki / Central Cairo
        maxConcurrentOrders: 6,
        rating: 4.95,
        totalDeliveriesCompleted: 342,
        shiftStartedAt: DateTime.now().subtract(const Duration(hours: 3, minutes: 15)),
        assignedZone: 'Cairo - Central & Giza',
        lastLocationUpdate: DateTime.now(),
      ),
      DriverModel(
        id: 'DRV-102',
        name: 'Youssef Taha',
        phone: '+20 102 777 4321',
        email: 'youssef.driver@deliveryhub.com',
        vehicleType: 'Delivery Van (Ford Transit)',
        licensePlate: 'GZ-4311',
        status: DriverStatus.onShift,
        currentLatitude: 29.9792,
        currentLongitude: 31.1342, // Pyramids of Giza District
        maxConcurrentOrders: 8,
        rating: 4.88,
        totalDeliveriesCompleted: 512,
        shiftStartedAt: DateTime.now().subtract(const Duration(hours: 1, minutes: 40)),
        assignedZone: 'Giza - Pyramids & West',
        lastLocationUpdate: DateTime.now(),
      ),
      DriverModel(
        id: 'DRV-104',
        name: 'Omar Khateeb',
        phone: '+20 109 888 1234',
        email: 'omar.driver@deliveryhub.com',
        vehicleType: 'Motorcycle (Honda CB125)',
        licensePlate: 'CA-5519',
        status: DriverStatus.onShift,
        currentLatitude: 30.0610,
        currentLongitude: 31.2210, // Zamalek & Nile
        maxConcurrentOrders: 5,
        rating: 4.80,
        totalDeliveriesCompleted: 156,
        shiftStartedAt: DateTime.now().subtract(const Duration(hours: 2, minutes: 10)),
        assignedZone: 'Cairo - Central & Giza',
        lastLocationUpdate: DateTime.now(),
      ),
      DriverModel(
        id: 'DRV-105',
        name: 'Tarek Zaki',
        phone: '+20 115 333 9988',
        email: 'tarek.driver@deliveryhub.com',
        vehicleType: 'Compact Car (Toyota Yaris)',
        licensePlate: 'GZ-7712',
        status: DriverStatus.inactive,
        currentLatitude: 29.9602,
        currentLongitude: 31.2568, // Maadi
        maxConcurrentOrders: 4,
        rating: 4.20,
        totalDeliveriesCompleted: 89,
        shiftStartedAt: null,
        assignedZone: 'Cairo - South Zone',
        lastLocationUpdate: DateTime.now().subtract(const Duration(days: 2)),
      ),
    ];
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

final FirebaseFirestore _firestore = FirebaseFirestore.instance;
final FirebaseAuth _auth = FirebaseAuth.instance;
final FirebaseMessaging _messaging = FirebaseMessaging.instance;

Future<UserCredential> signUp(
    String email, String password, String role) async {
  UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
    email: email,
    password: password,
  );

  // Save user role to Firestore
  await _firestore.collection('users').doc(userCredential.user!.uid).set({
    'userId': userCredential.user!.uid,
    'email': email,
    'role': role, // 'driver' or 'passenger'
    'createdAt': FieldValue.serverTimestamp(),
  });

  return userCredential;
}

// Sign in
Future<UserCredential> signIn(String email, String password) async {
  return await _auth.signInWithEmailAndPassword(
    email: email,
    password: password,
  );
}

Future<List<Map<String, dynamic>>> getFares() async {
  QuerySnapshot querySnapshot = await _firestore.collection('fares').get();
  return querySnapshot.docs
      .map((doc) => doc.data() as Map<String, dynamic>)
      .toList();
}

Future<int> calculateFare(double distance) async {
  // Fetch fare brackets from Firestore
  QuerySnapshot fareSnapshot = await _firestore.collection('fares').get();

  for (var doc in fareSnapshot.docs) {
    Map<String, dynamic> fareData = doc.data() as Map<String, dynamic>;
    if (distance >= fareData['minDistance'] &&
        distance <= fareData['maxDistance']) {
      return fareData['fare'];
    }
  }
  throw Exception('No fare found for distance $distance');
}

Future<void> createRide(String driverId, String routeId, int fare) async {
  await _firestore.collection('rides').doc().set({
    'driverId': driverId,
    'routeId': routeId,
    'fare': fare,
    'passengers': [],
    'isActive': true,
    'createdAt': FieldValue.serverTimestamp(),
  });
}

Stream<DocumentSnapshot> trackRidePayments(String rideId) {
  return _firestore.collection('rides').doc(rideId).snapshots();
}

Future<void> recordPayment(
    String rideId, String passengerId, int amount) async {
  await _firestore.collection('transactions').doc().set({
    'rideId': rideId,
    'passengerId': passengerId,
    'amount': amount,
    'status': 'completed',
    'timestamp': FieldValue.serverTimestamp(),
  });

  // Update the ride's passengers list
  DocumentReference rideRef = _firestore.collection('rides').doc(rideId);
  await rideRef.update({
    'passengers': FieldValue.arrayUnion([
      {'userId': passengerId, 'paid': true}
    ])
  });

  Future<bool> processPayment(String passengerId, int amount) async {
    // Call Telebirr API here
    await Future.delayed(Duration(seconds: 2)); // Simulate API delay
    return true; // Assume payment succeeded
  }

// Full payment flow
  Future<void> handlePayment(
      String rideId, String passengerId, int amount) async {
    bool paymentSuccess = await processPayment(passengerId, amount);

    if (paymentSuccess) {
      await recordPayment(rideId, passengerId, amount);
    } else {
      throw Exception('Payment failed');
    }
  }

  void initNotifications() {
    _messaging.requestPermission();

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('Received notification: ${message.notification?.title}');
    });
  }

// Send notification to driver when payment is received
  Future<void> notifyDriver(String driverId, String message) async {
    // Fetch driver's FCM token from Firestore
    DocumentSnapshot driverSnapshot =
        await _firestore.collection('users').doc(driverId).get();
    String? fcmToken = driverSnapshot['fcmToken'];

    if (fcmToken != null) {
      // Send via Firebase Cloud Functions or HTTP API
    }
  }

  Future<void> updateFare(double min, double max, int fare) async {
    await _firestore.collection('fares').add({
      'minDistance': min,
      'maxDistance': max,
      'fare': fare,
      'lastUpdated': FieldValue.serverTimestamp(),
    });
  }

// Admin-only: Add a new route
  Future<void> addRoute(String start, String end, double distance) async {
    await _firestore.collection('routes').add({
      'startPoint': start,
      'endPoint': end,
      'totalDistance': distance,
      'stops': [],
    });
  }

  Future<void> createRide(String driverId, String routeId, int fare) async {
    try {
      await _firestore.collection('rides').doc().set({
        'driverId': driverId,
        'routeId': routeId,
        'fare': fare,
        'passengers': [],
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Failed to create ride: $e');
      throw e; // Propagate error to UI
    }
  }
}

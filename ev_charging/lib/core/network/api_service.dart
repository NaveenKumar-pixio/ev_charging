import 'dart:developer' as developer;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'; // for kDebugMode

import '../utils/storage_helper.dart';

// Optional: import custom exceptions later
// import '../errors/app_exceptions.dart';

class ApiService {
  // Singleton pattern
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  late final Dio _dio;

  // Your real backend URL
  static const String baseUrl = 'https://onlyprojects.in/evcharging/api/';

  void initialize() {
    _dio = Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      followRedirects: true,
      maxRedirects: 5,
      validateStatus: (status) => status! < 500, // Accept 4xx for custom handling
    ));

    // Logging interceptor (very useful for debugging)
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (kDebugMode) {
            developer.log(
              '→ REQUEST [${options.method}] ${options.uri}\n'
              'Headers: ${options.headers}\n'
              'Data: ${options.data}',
              name: 'API_REQUEST',
            );
          }
          return handler.next(options);
        },
        onResponse: (response, handler) {
          if (kDebugMode) {
            developer.log(
              '← RESPONSE [${response.statusCode}] ${response.requestOptions.uri}\n'
              'Data: ${response.data}',
              name: 'API_RESPONSE',
            );
          }
          return handler.next(response);
        },
        onError: (DioException e, handler) {
          if (kDebugMode) {
            developer.log(
              '✗ ERROR [${e.response?.statusCode}] ${e.requestOptions.uri}\n'
              'Message: ${e.message}\n'
              'Response: ${e.response?.data}',
              name: 'API_ERROR',
            );
          }

          // Handle common auth errors
          if (e.response?.statusCode == 401) {
            // TODO: Logout user or refresh token
            developer.log('Unauthorized - Token expired?', name: 'API_ERROR');
          }

          return handler.next(e);
        },
      ),
    );
  }

  // Set auth token for all future requests
  Future<void> setAuthToken(param0) async {
    final token = await StorageHelper.getToken();
    if (token != null && token.isNotEmpty) {
      _dio.options.headers['Authorization'] = 'Bearer $token';
      developer.log('Auth token set: Bearer $token', name: 'API_AUTH');
    } else {
      _dio.options.headers.remove('Authorization');
      developer.log('No auth token found', name: 'API_AUTH');
    }
  }

  // --------------------------------------------------------------------------
  //  AUTH ENDPOINTS
  // --------------------------------------------------------------------------

  Future<Map<String, dynamic>> login({
    required String identifier,
    required String password,
  }) async {
    try {
      final response = await _dio.post(
        'login.php',
        data: {
          'identifier': identifier,
          'password': password,
        },
      );

      if (response.statusCode == 200) {
        return response.data as Map<String, dynamic>;
      } else {
        throw Exception('Login failed: ${response.statusMessage}');
      }
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String phone,
    required String vehicleNumber,
    required String password,
  }) async {
    try {
      final response = await _dio.post(
        'register.php',
        data: {
          'full_name': fullName,
          'email': email,
          'phone': phone,
          'vehicle_number': vehicleNumber,
          'password': password,
        },
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  // --------------------------------------------------------------------------
  //  STATIONS
  // --------------------------------------------------------------------------

  Future<Map<String, dynamic>> getChargingStations() async {
    try {
      final response = await _dio.get('get_stations.php');
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }
  Future<Map<String, dynamic>> getAvailableSlots({
  required int stationId,
  required String date, // 'yyyy-MM-dd'
}) async {
  try {
    final response = await _dio.get(
      'get_available_slots.php',
      queryParameters: {
        'station_id': stationId,
        'date': date,
      },
    );
    return response.data as Map<String, dynamic>;
  } on DioException catch (e) {
    throw _handleDioError(e);
  }
}

  // --------------------------------------------------------------------------
  //  BOOKINGS (all now use real user_id)
  // --------------------------------------------------------------------------

  Future<Map<String, dynamic>> bookSlot({
    required int stationId,
    required String date,        // 'yyyy-MM-dd'
    required String startTime,   // 'HH:mm'
    required int durationMinutes,
  }) async {
    final userId = await StorageHelper.getUserId();
    if (userId == null) throw Exception('User not logged in');

    try {
      final response = await _dio.post(
        'book_slot.php',
        data: {
          'user_id': int.parse(userId),  // Real user_id
          'station_id': stationId,
          'date': date,
          'start_time': startTime,
          'duration_minutes': durationMinutes,
        },
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  Future<Map<String, dynamic>> checkSlotAvailability({
    required int stationId,
    required String date,
    required String startTime,
    required int durationMinutes,
  }) async {
    final userId = await StorageHelper.getUserId();
    if (userId == null) throw Exception('User not logged in');

    try {
      final response = await _dio.post(
        'check_slot_availability.php',
        data: {
          'user_id': int.parse(userId),  // Optional, but good to send
          'station_id': stationId,
          'date': date,
          'start_time': startTime,
          'duration_minutes': durationMinutes,
        },
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  Future<Map<String, dynamic>> getMyBookings() async {
    final userId = await StorageHelper.getUserId();
    if (userId == null) throw Exception('User not logged in');

    try {
      final response = await _dio.get(
        'get_my_bookings.php',
        queryParameters: {'user_id': userId},
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  Future<Map<String, dynamic>> cancelBooking(int bookingId) async {
    final userId = await StorageHelper.getUserId();
    if (userId == null) throw Exception('User not logged in');

    try {
      final response = await _dio.post(
        'cancel_booking.php',
        data: {
          'booking_id': bookingId,
          'user_id': int.parse(userId),
        },
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  // --------------------------------------------------------------------------
  //  Error handling helper
  // --------------------------------------------------------------------------
  Exception _handleDioError(DioException e) {
    String message = 'Network error occurred';

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      message = 'Connection timeout. Please check your internet.';
    } else if (e.response != null) {
      final status = e.response?.statusCode;
      final serverMsg = e.response?.data['message'] ?? 'Server error';
      message = '$serverMsg (Code: $status)';
    } else if (e.error != null) {
      message = e.error.toString();
    }

    developer.log('Dio error: $message', name: 'API_ERROR');
    return Exception(message);
  }
}
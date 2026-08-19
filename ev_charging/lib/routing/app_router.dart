import 'package:ev_charging/features/booking/presentation/screens/booking_details_screen.dart';
import 'package:ev_charging/features/booking/presentation/screens/booking_success_screen.dart';
import 'package:ev_charging/features/routes/presentation/screens/route_planner_screen.dart';
import 'package:ev_charging/features/splash/presentation/screens/splash_screen.dart';
import 'package:ev_charging/features/station/presentation/screens/station_details_screen.dart';
import 'package:ev_charging/features/station/presentation/screens/stations_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/signup_screen.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/map/presentation/screens/map_screen.dart';
import '../features/booking/presentation/screens/my_bookings_screen.dart';
import '../features/profile/presentation/screens/profile_screen.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

final GoRouter router = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/splash',
  routes: [
    // Auth routes (no bottom nav)
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/signup',
      builder: (context, state) => const SignupScreen(),
    ),GoRoute(
      path: '/splash',
      builder: (context, state) => const SplashScreen(),
    ),
    // Add these to your routes list
GoRoute(
  path: '/stations',
  builder: (context, state) => const StationsListScreen(),
),
GoRoute(
  path: '/plan-route',
  builder: (context, state) => const RoutePlannerScreen(),
),

GoRoute(
  path: '/station/:id',
  builder: (context, state) => StationDetailsScreen(
    stationId: state.pathParameters['id']!,
  ),
),
GoRoute(
  path: '/booking_success/:bookingId/:otp/:totalCost/:stationName',
  name: 'booking_success',
  builder: (context, state) => BookingSuccessScreen(
    bookingId: int.parse(state.pathParameters['bookingId']!),
    otp: state.pathParameters['otp']!,
    totalCost: double.parse(state.pathParameters['totalCost']!),
    stationName: Uri.decodeComponent(state.pathParameters['stationName']!),
  ),
),
GoRoute(
  path: '/booking_details',
  builder: (context, state) {
    final booking = state.extra as Map<String, dynamic>;
    return BookingDetailsScreen(booking: booking);
  },
),
    // Shell with bottom navigation
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return ScaffoldWithBottomNav(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              builder: (context, state) => const HomeScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/map',
              builder: (context, state) => const MapScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/bookings',
              builder: (context, state) => const MyBookingsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              builder: (context, state) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);

// Scaffold wrapper with bottom nav
class ScaffoldWithBottomNav extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const ScaffoldWithBottomNav({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: navigationShell.currentIndex,
        onTap: (index) => navigationShell.goBranch(index),
        selectedItemColor: Theme.of(context).colorScheme.primary,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.map), label: 'Map'),
          BottomNavigationBarItem(icon: Icon(Icons.book_online), label: 'Bookings'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
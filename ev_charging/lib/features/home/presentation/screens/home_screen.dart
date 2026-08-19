import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/network/api_service.dart';
import '../../../../core/utils/storage_helper.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _userName;
  List<dynamic> _stations = [];
  bool _isLoadingUser = true;
  bool _isLoadingStations = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await Future.wait([
      _loadUserData(),
      _loadStations(),
    ]);
  }

  Future<void> _loadUserData() async {
    try {
      final name = await StorageHelper.getUserName();
      if (mounted) {
        setState(() {
          _userName = name ?? 'Guest';
          _isLoadingUser = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingUser = false);
      }
    }
  }

  Future<void> _loadStations() async {
    setState(() {
      _isLoadingStations = true;
      _errorMessage = null;
    });

    try {
      final api = ApiService();
      final response = await api.getChargingStations();

      if (response['success'] == true && mounted) {
        setState(() {
          _stations = response['stations'] ?? [];
          _isLoadingStations = false;
        });
      } else {
        throw Exception(response['message'] ?? 'Failed to load stations');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingStations = false;
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.backgroundWhite,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadData,
          color: theme.colorScheme.primary,
          child: CustomScrollView(
            slivers: [
              // App Bar / Header
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_isLoadingUser)
                              const SizedBox(
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(strokeWidth: 3),
                              )
                            else
                              Text(
                                'Hello${_userName != null ? ', $_userName' : ''}!',
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            const SizedBox(height: 4),
                            Text(
                              'Find & book EV chargers nearby',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: theme.colorScheme.primary.withOpacity(0.15),
                        child: Icon(
                          Icons.person_rounded,
                          color: theme.colorScheme.primary,
                          size: 32,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Search Bar
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: TextField(
                    readOnly: true,
                    decoration: InputDecoration(
                      hintText: 'Search stations or location...',
                      prefixIcon: const Icon(Icons.search_rounded, color: AppColors.primaryGreen),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    onTap: () {
                      // TODO: Navigate to search / filter screen
                    },
                  ),
                ),
              ),

              // Quick Stats
              // SliverToBoxAdapter(
              //   child: Padding(
              //     padding: const EdgeInsets.symmetric(horizontal: 20),
              //     child: Row(
              //       children: [
              //         Expanded(
              //           child: _buildStatCard(
              //             icon: Icons.bookmark_added_rounded,
              //             title: 'Active\nBookings',
              //             value: '3',
              //             color: AppColors.successGreen,
              //           ),
              //         ),
              //         const SizedBox(width: 16),
              //         Expanded(
              //           child: _buildStatCard(
              //             icon: Icons.ev_station_rounded,
              //             title: 'Nearby\nStations',
              //             value: '${_stations.length}',
              //             color: AppColors.primaryGreen,
              //           ),
              //         ),
              //       ],
              //     ),
              //   ),
              // ),

              const SliverToBoxAdapter(child: SizedBox(height: 32)),

              // Quick Actions Section
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'Quick Actions',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),

              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _buildActionTile(
  icon: Icons.calendar_today_rounded,
  title: 'Book a Slot',
  subtitle: 'Reserve your charging time',
  onTap: () {
    context.go('/stations');  // ← new route we'll add
  },
),

                    const SizedBox(height: 12),
                    _buildActionTile(
                      icon: Icons.map_rounded,
                      title: 'View Map',
                      subtitle: 'Explore all charging locations',
                      onTap: () => context.go('/map'),
                    ),
                    const SizedBox(height: 12),
                    _buildActionTile(
                      icon: Icons.history_rounded,
                      title: 'My Bookings',
                      subtitle: 'Upcoming & past sessions',
                      onTap: () => context.go('/bookings'),
                    ),
                    _buildActionTile(
  icon: Icons.route_rounded,
  title: 'Plan Route',
  subtitle: 'Find chargers on your journey',
  onTap: () => context.go('/plan-route'),
),
                  ]),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 32)),

              // Stations Section
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Nearby Stations',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go('/map'),
                        child: const Text('See all on map'),
                      ),
                    ],
                  ),
                ),
              ),

              // Stations list
              if (_isLoadingStations)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_errorMessage != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline_rounded, size: 48, color: Colors.red[300]),
                        const SizedBox(height: 16),
                        Text('Failed to load stations', style: TextStyle(color: Colors.red[700])),
                        Text(_errorMessage!, style: const TextStyle(color: Colors.grey)),
                        const SizedBox(height: 16),
                        OutlinedButton(
                          onPressed: _loadStations,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (_stations.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: Text('No stations found nearby')),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final station = _stations[index];
                        return _buildStationCard(station);
                      },
                      childCount: _stations.length,
                    ),
                  ),
                ),

              const SliverToBoxAdapter(child: SizedBox(height: 80)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String title,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 36),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, height: 1.3),
          ),
        ],
      ),
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: AppColors.primaryGreen.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.primaryGreen.withOpacity(0.25)),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppColors.primaryGreen, size: 32),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, color: AppColors.primaryGreen, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildStationCard(dynamic station) {
    final bool isFast = station['charger_type'] == 'Fast' || station['charger_type'] == 'Both';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: () {
          // TODO: navigate to station details
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Selected: ${station['name']}')),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: isFast ? AppColors.primaryGreen.withOpacity(0.15) : Colors.blue.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.ev_station_rounded,
                  color: isFast ? AppColors.primaryGreen : Colors.blue,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      station['name'] ?? 'Unnamed Station',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      station['address'] ?? 'No address',
                      style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isFast ? AppColors.primaryGreen.withOpacity(0.2) : Colors.blue.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            station['charger_type'] ?? 'Normal',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isFast ? AppColors.primaryGreen : Colors.blue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '₹${station['price_per_hour'] ?? '?'} / hr',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}
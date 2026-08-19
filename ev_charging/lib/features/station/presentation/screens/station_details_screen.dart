import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/network/api_service.dart';

class StationDetailsScreen extends StatefulWidget {
  final String stationId;

  const StationDetailsScreen({super.key, required this.stationId});

  @override
  State<StationDetailsScreen> createState() => _StationDetailsScreenState();
}

class _StationDetailsScreenState extends State<StationDetailsScreen> {
  Map<String, dynamic>? _station;
  bool _isLoadingStation = true;
  bool _isLoadingSlots = false;
  String? _error;

  DateTime? _selectedDate;
  TimeOfDay? _selectedStartTime;
  int _durationHours = 1;
  double _estimatedCost = 0.0;

  List<String> _availableSlots = []; // Real slots from API

  late Razorpay _razorpay;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);

    _fetchStationDetails();
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _fetchStationDetails() async {
    setState(() => _isLoadingStation = true);

    try {
      final api = ApiService();
      final response = await api.getChargingStations();

      if (response['success'] == true) {
        final stations = response['stations'] as List<dynamic>? ?? [];
        final station = stations.firstWhere(
          (s) => s['id'].toString() == widget.stationId,
          orElse: () => null,
        );

        if (station != null) {
          setState(() {
            _station = station;
            _estimatedCost = double.tryParse(station['price_per_hour']?.toString() ?? '0') ?? 0;
            _isLoadingStation = false;
          });
        } else {
          throw Exception('Station not found');
        }
      } else {
        throw Exception(response['message'] ?? 'Failed to load station');
      }
    } catch (e) {
      setState(() {
        _isLoadingStation = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _loadAvailableSlots() async {
    if (_selectedDate == null) return;

    setState(() {
      _isLoadingSlots = true;
      _availableSlots = [];
    });

    try {
      final api = ApiService();
      final formattedDate = DateFormat('yyyy-MM-dd').format(_selectedDate!);

      final response = await api.getAvailableSlots(
        stationId: int.parse(widget.stationId),
        date: formattedDate,
      );

      if (response['success'] == true) {
        setState(() {
          _availableSlots = List<String>.from(response['slots'] ?? []);
          _isLoadingSlots = false;
        });
      } else {
        throw Exception(response['message'] ?? 'Failed to load slots');
      }
    } catch (e) {
      setState(() {
        _isLoadingSlots = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading slots: $e')),
      );
    }
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) async {
    try {
      final api = ApiService();
      final formattedDate = DateFormat('yyyy-MM-dd').format(_selectedDate!);
      final formattedTime = '${_selectedStartTime!.hour.toString().padLeft(2, '0')}:${_selectedStartTime!.minute.toString().padLeft(2, '0')}';

      final bookResponse = await api.bookSlot(
        stationId: int.parse(widget.stationId),
        date: formattedDate,
        startTime: formattedTime,
        durationMinutes: _durationHours * 60,
      );

      if (bookResponse['success'] == true) {
        final bookingId = bookResponse['booking_id'];
        final otp = bookResponse['otp'];
        final totalCost = bookResponse['total_cost'];

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Booking confirmed!'), backgroundColor: Colors.green),
        );

        context.goNamed(
          'booking_success',
          pathParameters: {
            'bookingId': bookingId.toString(),
            'otp': otp,
            'totalCost': totalCost.toString(),
            'stationName': _station?['name'] ?? 'Station',
          },
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(bookResponse['message'] ?? 'Booking failed after payment')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error confirming booking: $e')),
      );
    }
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Payment failed: ${response.message}')),
    );
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('External wallet selected: ${response.walletName}')),
    );
  }

  void _openRazorpay() {
    final price = double.tryParse(_station?['price_per_hour']?.toString() ?? '0') ?? 0;
    final amount = (price * _durationHours * 100).toInt(); // in paise

    var options = {
      'key': 'rzp_test_SAsIr7GyCt1KTQ', // ← Your test key
      'amount': amount,
      'name': 'EV Charging App',
      'description': 'Charging Slot Booking - ${_station?['name']}',
      'prefill': {'contact': '9876543210', 'email': 'user@example.com'},
      'external': {'wallets': ['paytm']},
    };

    _razorpay.open(options);
  }

  void _bookSlot() async {
    if (_selectedDate == null || _selectedStartTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select date and time')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final api = ApiService();
      final formattedDate = DateFormat('yyyy-MM-dd').format(_selectedDate!);
      final formattedTime = '${_selectedStartTime!.hour.toString().padLeft(2, '0')}:${_selectedStartTime!.minute.toString().padLeft(2, '0')}';

      final avail = await api.checkSlotAvailability(
        stationId: int.parse(widget.stationId),
        date: formattedDate,
        startTime: formattedTime,
        durationMinutes: _durationHours * 60,
      );

      if (avail['success'] != true || avail['available'] != true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(avail['message'] ?? 'Slot unavailable')),
        );
        return;
      }

      // Availability OK → open Razorpay
      _openRazorpay();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_station?['name'] ?? 'Station Details'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text('Error: $_error'))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Station Info Card
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _station?['name'] ?? 'Unnamed Station',
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _station?['address'] ?? 'No address',
                                style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.textSecondary),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Chip(
                                    label: Text(_station?['charger_type'] ?? 'Normal'),
                                    backgroundColor: AppColors.primaryGreen.withOpacity(0.2),
                                  ),
                                  const SizedBox(width: 16),
                                  Text(
                                    '${_station?['power_rating'] ?? '?'} • ₹${_station?['price_per_hour'] ?? '?'} / hour',
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text('Total Slots: ${_station?['total_slots'] ?? '?'}'),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Booking Form
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Select Slot',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 16),

                              // Date
                              ListTile(
                                leading: const Icon(Icons.calendar_today),
                                title: Text(
                                  _selectedDate == null
                                      ? 'Select Date'
                                      : DateFormat('EEE, dd MMM yyyy').format(_selectedDate!),
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: _selectDate,
                              ),
                              const Divider(),

                              // Start Time (optional - can be removed if using grid only)
                              ListTile(
                                leading: const Icon(Icons.access_time),
                                title: Text(
                                  _selectedStartTime == null
                                      ? 'Select Start Time'
                                      : _selectedStartTime!.format(context),
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: _selectStartTime,
                              ),
                              const Divider(),

                              // Duration
                              ListTile(
                                leading: const Icon(Icons.timer),
                                title: const Text('Duration'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.remove),
                                      onPressed: _durationHours > 1
                                          ? () {
                                              setState(() {
                                                _durationHours--;
                                                _updateCost();
                                              });
                                            }
                                          : null,
                                    ),
                                    Text('$_durationHours hr'),
                                    IconButton(
                                      icon: const Icon(Icons.add),
                                      onPressed: () {
                                        setState(() {
                                          _durationHours++;
                                          _updateCost();
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 16),

                              // Estimated Cost
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Estimated Cost:', style: TextStyle(fontSize: 16)),
                                  Text(
                                    '₹${_estimatedCost.toStringAsFixed(2)}',
                                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 24),

                              // Book Button
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  icon: const Icon(Icons.check_circle),
                                  label: const Text('Book Slot', style: TextStyle(fontSize: 18)),
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                    backgroundColor: AppColors.primaryGreen,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  onPressed: _bookSlot,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Real Available Slots Grid
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Available Slots for ${_selectedDate == null ? "selected date" : DateFormat('dd MMM').format(_selectedDate!)}',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 12),

                              _slotsLoading
                                  ? const Center(child: CircularProgressIndicator())
                                  : _availableSlots.isEmpty
                                      ? const Center(child: Text('No available slots'))
                                      : GridView.builder(
                                          shrinkWrap: true,
                                          physics: const NeverScrollableScrollPhysics(),
                                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: 4,
                                            childAspectRatio: 1.8,
                                            crossAxisSpacing: 8,
                                            mainAxisSpacing: 8,
                                          ),
                                          itemCount: _availableSlots.length,
                                          itemBuilder: (context, index) {
                                            final slot = _availableSlots[index];
                                            final isSelected = _selectedStartTime != null &&
                                                '${_selectedStartTime!.hour.toString().padLeft(2, '0')}:${_selectedStartTime!.minute.toString().padLeft(2, '0')}' == slot;

                                            return GestureDetector(
                                              onTap: () {
                                                final parts = slot.split(':');
                                                setState(() {
                                                  _selectedStartTime = TimeOfDay(
                                                    hour: int.parse(parts[0]),
                                                    minute: int.parse(parts[1]),
                                                  );
                                                });
                                              },
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: isSelected ? AppColors.primaryGreen : AppColors.primaryGreen.withOpacity(0.15),
                                                  borderRadius: BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: isSelected ? AppColors.primaryGreen : Colors.transparent,
                                                    width: 2,
                                                  ),
                                                ),
                                                alignment: Alignment.center,
                                                child: Text(
                                                  slot,
                                                  style: TextStyle(
                                                    color: isSelected ? Colors.white : AppColors.primaryGreen,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
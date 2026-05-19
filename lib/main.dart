import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'journey_screen.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

Future<void> initializeNotifications() async {
  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');
  const DarwinInitializationSettings initializationSettingsIOS =
      DarwinInitializationSettings();
  const InitializationSettings initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
    iOS: initializationSettingsIOS,
  );
  await flutterLocalNotificationsPlugin.initialize(initializationSettings);
}

Future<void> showNotification(String title, String body) async {
  const AndroidNotificationDetails androidPlatformChannelSpecifics =
      AndroidNotificationDetails(
        'spot_notify_channel',
        'Spot Notify',
        channelDescription: 'Destination Alerts',
        importance: Importance.max,
        priority: Priority.high,
      );
  const NotificationDetails platformChannelSpecifics = NotificationDetails(
    android: androidPlatformChannelSpecifics,
  );
  await flutterLocalNotificationsPlugin.show(
    0,
    title,
    body,
    platformChannelSpecifics,
  );
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  await WakelockPlus.enable();
  StreamSubscription<Position>? positionStream;

  service.on('stopService').listen((event) {
    service.stopSelf();
    positionStream?.cancel();
    WakelockPlus.disable();
  });

  positionStream =
      Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 3,
        ),
      ).listen((Position position) {
        // Send the current position to the main app
        service.invoke('locationUpdate', {
          'latitude': position.latitude,
          'longitude': position.longitude,
          'timestamp': DateTime.now().toIso8601String(),
        });
      });
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  await WakelockPlus.enable();
  return true;
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Geolocator.requestPermission();
  await Geolocator.getCurrentPosition();

  // Initialize notifications for in-app alerts
  await initializeNotifications();

  // Initialize background service
  final service = FlutterBackgroundService();

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      isForegroundMode: true,
    ),
    iosConfiguration: IosConfiguration(
      onForeground: onStart,
      onBackground: onIosBackground,
    ),
  );

  runApp(const SpotNotifyApp());
}

class SpotNotifyApp extends StatelessWidget {
  const SpotNotifyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Spot Notify',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.light,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Spot Notify'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 40),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF2196F3).withOpacity(0.1),
                      const Color(0xFF1976D2).withOpacity(0.05),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.all(40),
                child: Icon(
                  Icons.location_on_outlined,
                  size: 80,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 40),
              Text(
                'Welcome to Spot Notify',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Never miss your destination',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 40),
              FilledButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const PermissionScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.arrow_forward),
                label: const Text("Get Started"),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PermissionScreen extends StatefulWidget {
  const PermissionScreen({super.key});

  @override
  State<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends State<PermissionScreen> {
  Future<void> _requestPermissions(BuildContext context) async {
    // Request location access only. This keeps the permission flow simple.
    var locStatus = await Permission.location.request();

    if (!mounted) return;

    if (locStatus.isGranted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const MapScreen()),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location permission denied')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Location Permission'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF2196F3).withOpacity(0.15),
                    const Color(0xFF1976D2).withOpacity(0.08),
                  ],
                ),
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.all(40),
              child: Icon(
                Icons.location_on,
                size: 80,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 30),
            Text(
              'Allow Location Access',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(
              'Spot Notify needs your location to alert you before reaching your destination.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 40),
            FilledButton(
              onPressed: () => _requestPermissions(context),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: const Text('Allow Location'),
            ),
          ],
        ),
      ),
    );
  }
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController mapController = MapController();
  TextEditingController searchController = TextEditingController();
  LatLng? destination;
  double alertDistance = 500; // meters
  StreamSubscription<Position>? positionStream;
  String locationText = "Getting location...";
  List<Map<String, dynamic>> searchSuggestions = [];
  Timer? _debounceTimer;
  bool isLoadingSuggestions = false;
  String? selectedPlaceName;

  @override
  void initState() {
    super.initState();
    getLocation();
    searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    _debounceTimer?.cancel();
    if (searchController.text.isEmpty) {
      setState(() {
        searchSuggestions = [];
      });
      return;
    }

    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      searchPlaceSuggestions(searchController.text);
    });
  }

  Future<void> getLocation() async {
    Position position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    setState(() {
      locationText = "Lat: ${position.latitude}\nLng: ${position.longitude}";
    });
  }

  Future<void> searchPlaceSuggestions(String query) async {
    if (query.isEmpty) return;

    setState(() {
      isLoadingSuggestions = true;
    });

    try {
      final url = Uri.parse(
        "https://nominatim.openstreetmap.org/search?q=$query&format=json&limit=5",
      );

      final response = await http.get(
        url,
        headers: {"User-Agent": "spot_notify_app"},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        setState(() {
          searchSuggestions = List<Map<String, dynamic>>.from(
            data.map(
              (item) => {
                'name': item['display_name'] ?? 'Unknown',
                'lat': double.parse(item['lat']),
                'lon': double.parse(item['lon']),
              },
            ),
          );
          isLoadingSuggestions = false;
        });
      }
    } catch (e) {
      print("Error searching places: $e");
      setState(() {
        isLoadingSuggestions = false;
      });
    }
  }

  void selectPlace(Map<String, dynamic> place) {
    setState(() {
      destination = LatLng(place['lat'], place['lon']);
      selectedPlaceName = place['name'];
      searchController.text = place['name'];
      searchSuggestions = [];
    });

    mapController.move(destination!, 15);
    startLocationTracking();
  }

  void startLocationTracking() {
    positionStream =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 3,
          ),
        ).listen((Position position) {
          if (destination != null) {
            double distance = Geolocator.distanceBetween(
              position.latitude,
              position.longitude,
              destination!.latitude,
              destination!.longitude,
            );

            print("Distance to destination: $distance");

            if (distance <= alertDistance) {
              triggerAlert();
            }
          }
        });
  }

  void triggerAlert() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Destination Nearby"),
        content: const Text("You are close to your destination."),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
            },
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    searchController.dispose();
    positionStream?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Select Destination"),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SearchBar(
              controller: searchController,
              hintText: "Search destination",
              leading: const Icon(Icons.search),
              trailing: isLoadingSuggestions
                  ? [
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: Padding(
                          padding: EdgeInsets.all(8),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ]
                  : [],
              shape: MaterialStateProperty.all(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          // Search Suggestions
          if (searchSuggestions.isNotEmpty)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                border: Border.all(
                  color: Theme.of(context).colorScheme.outline,
                  width: 1,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: searchSuggestions.length,
                itemBuilder: (context, index) {
                  final suggestion = searchSuggestions[index];
                  return Material(
                    child: InkWell(
                      onTap: () {
                        selectPlace(suggestion);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              suggestion['name'],
                              style: Theme.of(context).textTheme.bodyMedium,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (index < searchSuggestions.length - 1)
                              Divider(
                                height: 12,
                                color: Theme.of(context).colorScheme.outline,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Alert Distance",
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButton<double>(
                    value: alertDistance,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(value: 200, child: Text("200 meters")),
                      DropdownMenuItem(value: 500, child: Text("500 meters")),
                      DropdownMenuItem(value: 1000, child: Text("1 km")),
                      DropdownMenuItem(value: 2000, child: Text("2 km")),
                    ],
                    onChanged: (value) {
                      setState(() {
                        alertDistance = value!;
                      });
                    },
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton.icon(
              onPressed: () {
                if (destination == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Please search and select a destination"),
                    ),
                  );
                  return;
                }

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AlertOptionsScreen(
                      destination: destination!,
                      alertDistance: alertDistance,
                      destinationName:
                          selectedPlaceName ?? searchController.text,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.arrow_forward),
              label: const Text("Next"),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
            ),
          ),
          Expanded(
            child: FlutterMap(
              mapController: mapController,
              options: MapOptions(
                initialCenter: LatLng(37.4219983, -122.084),
                initialZoom: 15,
              ),
              children: [
                TileLayer(
                  urlTemplate: "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
                  userAgentPackageName: 'com.example.spot_notify',
                ),
                MarkerLayer(
                  markers: [
                    if (destination != null)
                      Marker(
                        point: destination!,
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.location_on,
                          color: Theme.of(context).colorScheme.error,
                          size: 40,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AlertOptionsScreen extends StatefulWidget {
  final String destinationName;
  final LatLng destination;
  final double alertDistance;

  const AlertOptionsScreen({
    super.key,
    required this.destination,
    required this.alertDistance,
    required this.destinationName,
  });

  @override
  State<AlertOptionsScreen> createState() => _AlertOptionsScreenState();
}

class _AlertOptionsScreenState extends State<AlertOptionsScreen> {
  bool vibrationEnabled = false;
  bool voiceEnabled = false;
  bool soundEnabled = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Alert Settings"),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              "How should we alert you?",
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            Card(
              child: SwitchListTile(
                title: Text(
                  "Continuous Vibration",
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                subtitle: const Text("Vibrate when you approach destination"),
                value: vibrationEnabled,
                onChanged: (val) {
                  setState(() {
                    vibrationEnabled = val;
                  });
                },
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: SwitchListTile(
                title: Text(
                  "Voice Alert",
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                subtitle: const Text("Speak destination distance when nearby"),
                value: voiceEnabled,
                onChanged: (val) {
                  setState(() {
                    voiceEnabled = val;
                  });
                },
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: SwitchListTile(
                title: Text(
                  "Alarm Sound",
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                subtitle: const Text("Play an alarm when destination is near"),
                value: soundEnabled,
                onChanged: (val) {
                  setState(() {
                    soundEnabled = val;
                  });
                },
              ),
            ),
            const SizedBox(height: 40),
            FilledButton(
              onPressed: () {
                if (!vibrationEnabled && !voiceEnabled && !soundEnabled) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Please select at least one alert option"),
                    ),
                  );
                  return;
                }
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => JourneyScreen(
                      destination: widget.destination,
                      destinationName: widget.destinationName,
                      alertDistance: widget.alertDistance,
                      vibrationEnabled: vibrationEnabled,
                      voiceEnabled: voiceEnabled,
                      soundEnabled: soundEnabled,
                    ),
                  ),
                );
              },
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              child: const Text("Start Journey"),
            ),
          ],
        ),
      ),
    );
  }
}

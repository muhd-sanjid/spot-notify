import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:vibration/vibration.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_background_service/flutter_background_service.dart';

class JourneyScreen extends StatefulWidget {
  final String destinationName;
  final LatLng destination;
  final double alertDistance;
  final bool vibrationEnabled;
  final bool voiceEnabled;
  final bool soundEnabled;

  JourneyScreen({
    super.key,
    required this.destinationName,
    required this.destination,
    required this.alertDistance,
    required this.vibrationEnabled,
    required this.voiceEnabled,
    required this.soundEnabled,
  });

  @override
  State<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends State<JourneyScreen> {
  final FlutterTts flutterTts = FlutterTts();
  AudioPlayer player = AudioPlayer();
  final FlutterBackgroundService backgroundService = FlutterBackgroundService();
  bool alarmTriggered = false;
  StreamSubscription<Position>? positionStream;
  double? distanceRemaining;

  @override
  void initState() {
    super.initState();
    alarmTriggered = false;
    startTracking();
  }

  void startTracking() async {
    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      _updateDistance(position.latitude, position.longitude);
    } catch (_) {
      // Ignore initial position failures and wait for the stream.
    }

    positionStream =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 3,
          ),
        ).listen((Position position) {
          _updateDistance(position.latitude, position.longitude);
        });
  }

  void _updateDistance(double latitude, double longitude) {
    double distance = Geolocator.distanceBetween(
      latitude,
      longitude,
      widget.destination.latitude,
      widget.destination.longitude,
    );

    setState(() {
      distanceRemaining = distance;
    });

    if (distance <= widget.alertDistance && !alarmTriggered) {
      alarmTriggered = true;
      triggerAlert();
    }
  }

  void triggerAlert() {
    if (widget.soundEnabled) {
      player.play(AssetSource('sound/classic_alarm_clock.mp3'));
    }

    if (widget.voiceEnabled) {
      flutterTts.speak(
        "Your destination is ${distanceRemaining!.toStringAsFixed(0)} meters away",
      );
    }

    if (widget.vibrationEnabled) {
      Vibration.vibrate(pattern: [0, 1000, 500], repeat: 0);
    }

    // Show in-app snackbar
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          "You are near your destination! (${formatDistance(distanceRemaining!)})",
        ),
        duration: const Duration(seconds: 5),
      ),
    );

    // Also send notification that will show even if app is backgrounded
    final FlutterLocalNotificationsPlugin notificationsPlugin =
        FlutterLocalNotificationsPlugin();
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'spot_notify_channel',
          'Spot Notify',
          channelDescription: 'Destination Alerts',
          importance: Importance.max,
          priority: Priority.high,
        );
    const NotificationDetails details = NotificationDetails(
      android: androidDetails,
    );
    notificationsPlugin.show(
      DateTime.now().millisecond,
      'Destination Alert!',
      'You are near ${widget.destinationName} (${formatDistance(distanceRemaining!)})',
      details,
    );
  }

  @override
  void dispose() {
    backgroundService.invoke('stopService');
    positionStream?.cancel();
    super.dispose();
  }

  String formatDistance(double distance) {
    if (distance >= 1000) {
      return "${(distance / 1000).toStringAsFixed(2)} km";
    } else {
      return "${distance.toStringAsFixed(0)} meters";
    }
  }

  @override
  Widget build(BuildContext context) {
    final isFarAway =
        distanceRemaining == null || distanceRemaining! > widget.alertDistance;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Journey Active"),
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
                    Theme.of(context).colorScheme.primary.withOpacity(0.15),
                    Theme.of(context).colorScheme.primary.withOpacity(0.05),
                  ],
                ),
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.all(40),
              child: Icon(
                Icons.navigation,
                size: 90,
                color: isFarAway
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.error,
              ),
            ),
            const SizedBox(height: 30),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text(
                      "Destination",
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.destinationName,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Card(
              color: isFarAway
                  ? Theme.of(context).colorScheme.primaryContainer
                  : Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Text(
                      "Distance Remaining",
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: isFarAway
                            ? Theme.of(context).colorScheme.onPrimaryContainer
                            : Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      distanceRemaining == null
                          ? "Calculating..."
                          : formatDistance(distanceRemaining!),
                      style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: isFarAway
                            ? Theme.of(context).colorScheme.onPrimaryContainer
                            : Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 40),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: () {
                player.stop();
                flutterTts.stop();
                Vibration.cancel();
                positionStream?.cancel();
                Navigator.pop(context);
              },
              icon: const Icon(Icons.stop_circle),
              label: const Text("Cancel Journey"),
            ),
          ],
        ),
      ),
    );
  }
}

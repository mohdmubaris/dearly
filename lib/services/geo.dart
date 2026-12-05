import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart' show IconData, Icons;

import '../core/config.dart';

class GeoPlace {
  const GeoPlace(this.name, this.detail, this.point);

  final String name;
  final String detail;
  final LatLng point;
}

class Weather {
  const Weather(this.temp, this.code, this.offsetSeconds, this.isDay);

  final double temp;
  final int code;
  final int offsetSeconds;
  final bool isDay;

  String get label => switch (code) {
    0 => isDay ? 'Clear' : 'Clear night',
    1 || 2 => 'Partly cloudy',
    3 => 'Cloudy',
    45 || 48 => 'Foggy',
    >= 51 && <= 57 => 'Drizzle',
    >= 61 && <= 67 => 'Rain',
    >= 71 && <= 77 => 'Snow',
    >= 80 && <= 82 => 'Showers',
    85 || 86 => 'Snow showers',
    >= 95 => 'Thunderstorm',
    _ => 'Mild',
  };

  IconData get icon => switch (code) {
    0 => isDay ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded,
    1 || 2 => Icons.wb_cloudy_rounded,
    3 => Icons.cloud_rounded,
    45 || 48 => Icons.foggy,
    >= 51 && <= 67 => Icons.water_drop_rounded,
    >= 71 && <= 77 => Icons.ac_unit_rounded,
    >= 80 && <= 82 => Icons.grain_rounded,
    85 || 86 => Icons.ac_unit_rounded,
    >= 95 => Icons.thunderstorm_rounded,
    _ => Icons.wb_cloudy_rounded,
  };
}

class Geo {
  static const _headers = {'Accept': 'application/json'};

  static Future<dynamic> _get(String base, Map<String, String> query) async {
    final uri = Uri.parse(base).replace(queryParameters: query);
    final res = await http
        .get(uri, headers: kIsWeb ? _headers : {..._headers, 'User-Agent': 'Dearly/${AppConfig.version}'})
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) throw Exception('Request failed (${res.statusCode})');
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  static Future<LatLng?> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return null;
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
      return LatLng(p.latitude, p.longitude);
    } catch (e) {
      debugPrint('Location: $e');
      return null;
    }
  }

  static Future<List<GeoPlace>> cities(String query) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    try {
      final json = await _get(AppConfig.citySearch, {'name': q, 'count': '6', 'language': 'en', 'format': 'json'});
      final results = (json as Map)['results'];
      if (results is! List) return const [];
      return [
        for (final r in results.whereType<Map>())
          GeoPlace(
            '${r['name']}',
            [r['admin1'], r['country']].where((e) => e != null && '$e'.isNotEmpty).join(', '),
            LatLng((r['latitude'] as num).toDouble(), (r['longitude'] as num).toDouble()),
          ),
      ];
    } catch (e) {
      debugPrint('City search: $e');
      return const [];
    }
  }

  static Future<List<GeoPlace>> places(String query) async {
    final q = query.trim();
    if (q.length < 3) return const [];
    try {
      final json = await _get(AppConfig.placeSearch, {'q': q, 'format': 'jsonv2', 'limit': '6'});
      if (json is! List) return const [];
      return [
        for (final r in json.whereType<Map>())
          if (double.tryParse('${r['lat']}') != null && double.tryParse('${r['lon']}') != null)
            GeoPlace(
              ('${r['name'] ?? ''}'.isNotEmpty ? '${r['name']}' : '${r['display_name']}'.split(',').first).trim(),
              '${r['display_name'] ?? ''}',
              LatLng(double.parse('${r['lat']}'), double.parse('${r['lon']}')),
            ),
      ];
    } catch (e) {
      debugPrint('Place search: $e');
      return const [];
    }
  }

  static Future<Weather?> weather(LatLng at) async {
    try {
      final json =
          await _get(AppConfig.weather, {
                'latitude': at.latitude.toStringAsFixed(3),
                'longitude': at.longitude.toStringAsFixed(3),
                'current': 'temperature_2m,weather_code,is_day',
                'timezone': 'auto',
              })
              as Map;
      final current = json['current'] as Map;
      return Weather(
        (current['temperature_2m'] as num).toDouble(),
        (current['weather_code'] as num).toInt(),
        (json['utc_offset_seconds'] as num).toInt(),
        current['is_day'] == 1,
      );
    } catch (e) {
      debugPrint('Weather: $e');
      return null;
    }
  }

  static double km(LatLng a, LatLng b) {
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(b.latitude - a.latitude);
    final dLng = rad(b.longitude - a.longitude);
    final h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(a.latitude)) * math.cos(rad(b.latitude)) * math.pow(math.sin(dLng / 2), 2);
    return 2 * r * math.asin(math.min(1, math.sqrt(h)));
  }
}

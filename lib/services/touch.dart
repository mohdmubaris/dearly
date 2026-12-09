import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../data/chat.dart';
import '../data/store.dart';
import '../ui/kit.dart';

enum TouchTap { click, light, medium, heavy, buzz }

class TouchStep {
  const TouchStep(this.at, this.tap);

  final int at;
  final TouchTap tap;
}

class TouchPattern {
  const TouchPattern({
    required this.id,
    required this.label,
    required this.description,
    required this.icon,
    required this.steps,
    required this.sent,
    this.urgent = false,
    this.wiggle = false,
  });

  final String id;
  final String label;
  final String description;
  final IconData icon;
  final List<TouchStep> steps;
  final String sent;
  final bool urgent;
  final bool wiggle;

  int get length => steps.isEmpty ? 0 : steps.last.at + (steps.last.tap == TouchTap.buzz ? 420 : 240);

  Duration get duration => Duration(milliseconds: length);

  double intensity(double ms) {
    var total = 0.0;
    for (final s in steps) {
      if (ms < s.at) break;
      final dt = ms - s.at;
      final decay = s.tap == TouchTap.buzz ? 320.0 : 130.0;
      total += _strength(s.tap) * math.exp(-dt / decay);
    }
    return total.clamp(0.0, 1.0);
  }

  static double _strength(TouchTap tap) => switch (tap) {
    TouchTap.click => 0.35,
    TouchTap.light => 0.55,
    TouchTap.medium => 0.78,
    TouchTap.heavy => 1.0,
    TouchTap.buzz => 1.0,
  };
}

List<TouchStep> _repeat(List<TouchStep> beat, int times, int every) => [
  for (var i = 0; i < times; i++)
    for (final s in beat) TouchStep(s.at + i * every, s.tap),
];

final touchPatterns = <TouchPattern>[
  const TouchPattern(
    id: 'thinking',
    label: 'Thinking of you',
    description: 'A soft double tap',
    icon: Icons.bubble_chart_rounded,
    sent: 'is thinking of you',
    steps: [TouchStep(0, TouchTap.light), TouchStep(190, TouchTap.light)],
  ),
  TouchPattern(
    id: 'heartbeat',
    label: 'Heartbeat',
    description: 'A slow two-beat pulse, three times',
    icon: Icons.favorite_rounded,
    sent: 'sent a heartbeat',
    steps: _repeat(const [TouchStep(0, TouchTap.heavy), TouchStep(170, TouchTap.medium)], 3, 1000),
  ),
  const TouchPattern(
    id: 'good',
    label: 'Good news',
    description: 'Three quick happy taps',
    icon: Icons.celebration_rounded,
    sent: 'has good news',
    steps: [TouchStep(0, TouchTap.click), TouchStep(110, TouchTap.light), TouchStep(220, TouchTap.medium), TouchStep(380, TouchTap.heavy)],
  ),
  TouchPattern(
    id: 'needyou',
    label: 'I need you',
    description: 'Long strong pulses that repeat',
    icon: Icons.notifications_active_rounded,
    sent: 'needs you',
    urgent: true,
    wiggle: true,
    steps: _repeat(const [TouchStep(0, TouchTap.buzz), TouchStep(520, TouchTap.heavy), TouchStep(660, TouchTap.heavy)], 3, 1300),
  ),
  const TouchPattern(
    id: 'callme',
    label: 'Call me',
    description: 'A rising buzz',
    icon: Icons.phone_in_talk_rounded,
    sent: 'wants you to call',
    wiggle: true,
    steps: [
      TouchStep(0, TouchTap.click),
      TouchStep(110, TouchTap.click),
      TouchStep(210, TouchTap.light),
      TouchStep(300, TouchTap.light),
      TouchStep(380, TouchTap.medium),
      TouchStep(450, TouchTap.medium),
      TouchStep(510, TouchTap.heavy),
      TouchStep(560, TouchTap.heavy),
      TouchStep(640, TouchTap.buzz),
    ],
  ),
];

TouchPattern touchPattern(String id) => touchPatterns.firstWhere((p) => p.id == id, orElse: () => touchPatterns.first);

int _playing = 0;

void _fire(TouchTap tap) {
  if (!Haptic.enabled) return;
  switch (tap) {
    case TouchTap.click:
      HapticFeedback.selectionClick();
    case TouchTap.light:
      HapticFeedback.lightImpact();
    case TouchTap.medium:
      HapticFeedback.mediumImpact();
    case TouchTap.heavy:
      HapticFeedback.heavyImpact();
    case TouchTap.buzz:
      HapticFeedback.vibrate();
  }
}

Future<void> playTouch(String id) async {
  final pattern = touchPattern(id);
  final run = ++_playing;
  var clock = 0;
  for (final step in pattern.steps) {
    final wait = step.at - clock;
    if (wait > 0) await Future<void>.delayed(Duration(milliseconds: wait));
    if (run != _playing) return;
    clock = step.at;
    _fire(step.tap);
  }
}

void stopTouch() => _playing++;

class TouchHeartbeat {
  Timer? _timer;
  Timer? _second;

  bool get running => _timer != null;

  void start({int every = 1050}) {
    if (_timer != null) return;
    void beat() {
      _fire(TouchTap.medium);
      _second?.cancel();
      _second = Timer(const Duration(milliseconds: 170), () => _fire(TouchTap.light));
    }

    beat();
    _timer = Timer.periodic(Duration(milliseconds: every), (_) => beat());
  }

  void stop() {
    _timer?.cancel();
    _second?.cancel();
    _timer = null;
    _second = null;
  }
}

Timer? _demoTouch;

String touchReplyText(String reply) => reply == 'callme' ? 'Calling you now' : 'I am okay';

extension TouchStore on Store {
  List<Item> get touches => sorted(Kind.touch);

  Item? get latestPartnerTouch {
    Item? best;
    for (final t in all(Kind.touch)) {
      if (isMine(t)) continue;
      if (best == null || t.createdAt.isAfter(best.createdAt)) best = t;
    }
    return best;
  }

  bool get canTouch => signedIn && !solo && (paired || isDemo);

  Item sendTouch(String id, {String? reply, String? answers, bool chat = true}) {
    final pattern = touchPattern(id);
    final item = add(Kind.touch, {'pattern': pattern.id, 'urgent': pattern.urgent, 'reply': ?reply, 'answers': ?answers});
    if (chat && chatAvailable(this)) {
      if (reply != null) {
        add(Kind.message, {'type': 'text', 'text': touchReplyText(reply), 'via': 'touch'});
      } else {
        sendTouchMessage(pattern.id, pattern.label, touchId: item.id);
      }
    }
    if (isDemo && reply == null) _demoAnswerTouch(pattern.id);
    return item;
  }

  Item replyTouch(Item touch, String reply) => sendTouch(reply == 'callme' ? 'callme' : 'thinking', reply: reply, answers: touch.id);

  void _demoAnswerTouch(String sent) {
    _demoTouch?.cancel();
    final back = switch (sent) {
      'needyou' => 'callme',
      'callme' => 'callme',
      'good' => 'heartbeat',
      'heartbeat' => 'heartbeat',
      _ => 'thinking',
    };
    _demoTouch = Timer(Duration(milliseconds: 4200 + math.Random().nextInt(1800)), () {
      if (!isDemo) return;
      final reply = sent == 'needyou' || sent == 'callme' ? 'callme' : null;
      final item = add(Kind.touch, {'pattern': back, 'urgent': false, 'reply': ?reply}, author: Store.placeholderPartner);
      if (chatAvailable(this)) {
        add(
          Kind.message,
          reply != null
              ? {'type': 'text', 'text': touchReplyText(reply), 'via': 'touch'}
              : {'type': 'touch', 'pattern': back, 'text': touchPattern(back).label, 'touch': item.id},
          author: Store.placeholderPartner,
        );
      }
    });
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'store.dart';

bool chatAvailable(Store store) => store.signedIn && !store.solo && (store.paired || store.isDemo);

const chatReactions = [
  Choice('heart', 'Love', Icons.favorite_rounded),
  Choice('laugh', 'Haha', Icons.sentiment_very_satisfied_rounded),
  Choice('wow', 'Wow', Icons.auto_awesome_rounded),
  Choice('sad', 'Sad', Icons.sentiment_dissatisfied_rounded),
  Choice('like', 'Like', Icons.thumb_up_rounded),
];

Choice reactionOf(String id) => choiceOf(chatReactions, id);

const chatPings = [Choice('heart', 'Heart', Icons.favorite_rounded), Choice('hug', 'Hug', Icons.volunteer_activism_rounded)];

class ChatPresence {
  static int _open = 0;

  static bool get isOpen => _open > 0;

  static void enter() => _open++;

  static void leave() => _open = _open > 0 ? _open - 1 : 0;
}

Timer? _demoTyping;
Timer? _demoReply;

const _demoLines = [
  'That made me smile.',
  'Same here, honestly.',
  'Counting the days.',
  'Tell me everything tonight?',
  'You always know what to say.',
  'Ha, stop it.',
  'Noted. Very important information.',
  'Wish you were here right now.',
];

String _demoAnswer(String text, int turn) {
  final t = text.toLowerCase();
  if (t.contains('miss')) return 'Miss you more.';
  if (t.contains('love')) return 'Love you too.';
  if (t.contains('night')) return 'Night night. Sleep well.';
  if (t.contains('morning')) return 'Morning, you.';
  if (t.contains('hungry') || t.contains('dinner') || t.contains('food')) return 'Now I want shawarma.';
  if (t.contains('?')) return 'Hmm, yes. Obviously.';
  return _demoLines[turn % _demoLines.length];
}

String messagePreview(Store store, Item m) {
  switch (m.type) {
    case 'voice':
      return 'Voice note, ${voiceLength(m.i('seconds'))}';
    case 'touch':
      return 'Sent a touch';
    case 'ping':
      return m.s('ping') == 'hug' ? 'Sent a hug' : 'Sent a heart';
    default:
      return m.text;
  }
}

String voiceLength(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

extension ChatStore on Store {
  List<Item> get messages => sorted(Kind.message, (a, b) => a.createdAt.compareTo(b.createdAt));

  Iterable<Item> get _partnerMessages => all(Kind.message).where((m) => !isMine(m));

  int get unreadCount => _partnerMessages.where((m) => !m.b('seen')).length;

  Item? get lastMessage {
    Item? last;
    for (final m in all(Kind.message)) {
      if (last == null || m.createdAt.isAfter(last.createdAt)) last = m;
    }
    return last;
  }

  void markSeen() {
    if (!signedIn) return;
    final pending = _partnerMessages.where((m) => !m.b('seen')).toList();
    for (final m in pending) {
      update(m, {'seen': true});
    }
  }

  Item sendText(String text, {String? reply}) {
    final item = add(Kind.message, {'type': 'text', 'text': text.trim(), 'reply': ?reply});
    stopTyping();
    if (isDemo) _scheduleDemoReply(text);
    return item;
  }

  Item sendVoice(String mediaId, int seconds, {String? mime, String? reply}) {
    final item = add(Kind.message, {'type': 'voice', 'text': '', 'audio': mediaId, 'seconds': seconds, 'mime': ?mime, 'reply': ?reply});
    stopTyping();
    if (isDemo) _scheduleDemoReply('voice');
    return item;
  }

  Item sendChatPing(String ping) {
    final item = add(Kind.message, {'type': 'ping', 'ping': ping, 'text': ping == 'hug' ? 'Hug' : 'Heart'});
    if (isDemo) _scheduleDemoReply(ping == 'hug' ? 'hug' : 'love');
    return item;
  }

  Item sendTouchMessage(String pattern, String label, {String? touchId}) =>
      add(Kind.message, {'type': 'touch', 'pattern': pattern, 'text': label, 'touch': ?touchId});

  String? reactionOfMe(Item m) => m.map('reactions')[me] as String?;

  void react(Item message, String? reaction) {
    final map = message.map('reactions');
    if (reaction == null || map[me] == reaction) {
      map.remove(me);
    } else {
      map[me] = reaction;
    }
    update(message, {'reactions': map.isEmpty ? null : map});
  }

  void typing() {
    if (!signedIn) return;
    final last = profile.t('typingAt');
    final now = DateTime.now().toUtc();
    if (last != null && now.difference(last).inMilliseconds.abs() < 3000) return;
    update(profile, {'typingAt': now.toIso8601String()});
  }

  void stopTyping() {
    if (!signedIn || profile.t('typingAt') == null) return;
    update(profile, {'typingAt': null});
  }

  bool get partnerTyping {
    final at = partnerProfile?.t('typingAt');
    if (at == null) return false;
    final ms = DateTime.now().toUtc().difference(at).inMilliseconds;
    return ms > -3000 && ms < 6000;
  }

  DateTime? get partnerLastActive {
    DateTime? best;
    for (final m in _partnerMessages) {
      if (best == null || m.createdAt.isAfter(best)) best = m.createdAt;
    }
    final p = partnerProfile;
    if (p != null && (paired || isDemo) && (best == null || p.updatedAt.isAfter(best))) best = p.updatedAt;
    return best;
  }

  void _scheduleDemoReply(String text) {
    _demoTyping?.cancel();
    _demoReply?.cancel();
    final rnd = math.Random();
    final wait = 2000 + rnd.nextInt(2000);
    _demoTyping = Timer(const Duration(milliseconds: 650), () {
      if (!isDemo) return;
      for (final m in all(Kind.message).where((m) => isMine(m) && !m.b('seen')).toList()) {
        update(m, {'seen': true});
      }
      final p = partnerProfile;
      if (p != null) update(p, {'typingAt': DateTime.now().toUtc().toIso8601String()});
    });
    _demoReply = Timer(Duration(milliseconds: wait), () {
      if (!isDemo) return;
      final p = partnerProfile;
      if (p != null) update(p, {'typingAt': null});
      final turn = _partnerMessages.length;
      add(Kind.message, {'type': 'text', 'text': _demoAnswer(text, turn)}, author: Store.placeholderPartner);
    });
  }
}

void seedChat(Store store) {
  final now = DateTime.now();
  const p = Store.placeholderPartner;
  DateTime day(int back, int hour, int minute) => DateTime(now.year, now.month, now.day - back, hour, minute);
  DateTime before(int minutes) => now.subtract(Duration(minutes: minutes));

  void say(String text, DateTime at, {bool partner = false, bool seen = true, Map<String, String>? reactions}) {
    store.add(Kind.message, {'type': 'text', 'text': text, if (seen) 'seen': true, 'reactions': ?reactions}, author: partner ? p : null, at: at);
  }

  say('Morning. Did you sleep at all?', day(1, 8, 12), partner: true);
  say('A little. Dreamt we missed the train again.', day(1, 8, 20));
  say('Best delay of our lives though.', day(1, 8, 21), partner: true, reactions: {store.me: 'heart'});
  say('Booked the ramen place for the night I land.', day(1, 21, 40));
  store.add(Kind.message, {'type': 'ping', 'ping': 'heart', 'text': 'Heart', 'seen': true}, author: p, at: day(1, 21, 42));
  say('You remembered.', day(1, 21, 43), partner: true);
  say('Big day today. You will be brilliant.', before(190));
  say('Thank you. Nervous but ready.', before(176), partner: true);
  say('Call me after?', before(41));
  say('Just finished. I think it went really well', before(12), partner: true, seen: false);
  say('Tell you everything tonight', before(11), partner: true, seen: false);
}

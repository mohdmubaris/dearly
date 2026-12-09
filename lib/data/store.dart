import 'dart:convert';

import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../core/content.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/secure.dart';
import 'dreams.dart';

class Upcoming {
  Upcoming({required this.title, required this.date, required this.type, this.item, this.milestone = false});

  final String title;
  final DateTime date;
  final String type;
  final Item? item;
  final bool milestone;

  int get daysLeft => daysBetween(DateTime.now(), date);
  String get key => item?.id ?? 'm:$title';
}

class Alert {
  Alert(this.key, this.title, this.body, this.at);

  final String key;
  final String title;
  final String body;
  final DateTime at;
}

class Store extends ChangeNotifier {
  Store._(this._meta);

  final Box<dynamic> _meta;
  Box<String>? _box;
  final Map<String, Item> _items = {};
  String _me = '';

  bool vaultOpen = false;
  bool locked = false;
  VoidCallback? onLocalChange;

  static const placeholderPartner = 'partner';
  static const coupleItem = 'couple';

  static Future<Store> open() async {
    final store = Store._(await Hive.openBox<dynamic>('meta'));
    final last = store.session;
    if (last != null) await store.useAccount(last);
    return store;
  }

  static String _boxName(String id) => 'items_${id.replaceAll(RegExp('[^a-zA-Z0-9]'), '').toLowerCase()}';

  String? get session => _meta.get('session') as String?;
  bool get signedIn => _box != null && _me.isNotEmpty;
  String get me => _me;

  Future<void> useAccount(String id) async {
    _box = await Hive.openBox<String>(_boxName(id));
    _items.clear();
    for (final raw in _box!.values) {
      try {
        final item = Item.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
        _items[item.id] = item;
      } catch (_) {
        continue;
      }
    }
    _me = id;
    await _meta.put('session', id);
    if (_items[id] == null) {
      _put(Item(id: id, kind: Kind.profile, data: {'name': ''}, author: id, createdAt: DateTime.now(), updatedAt: DateTime.now(), dirty: true));
    }
    vaultOpen = false;
    locked = hasPasscode && lockOnOpen;
    notifyListeners();
  }

  Future<void> closeAccount() async {
    await _meta.delete('session');
    _items.clear();
    _box = null;
    _me = '';
    vaultOpen = false;
    locked = false;
    notifyListeners();
  }

  Future<void> wipeAccount(String id) async {
    final name = _boxName(id);
    if (_me == id) await closeAccount();
    try {
      if (Hive.isBoxOpen(name)) await Hive.box<String>(name).clear();
      await Hive.deleteBoxFromDisk(name);
    } catch (_) {}
    for (final key in _meta.keys.where((k) => k is String && k.startsWith('$id/')).toList()) {
      await _meta.delete(key);
    }
  }

  dynamic device(String key) => _meta.get(key);

  void setDevice(String key, dynamic value) {
    if (value == null) {
      _meta.delete(key);
    } else {
      _meta.put(key, value);
    }
  }

  dynamic account(String key) => _meta.get('$_me/$key');

  void setAccount(String key, dynamic value, {bool notify = true}) {
    if (value == null) {
      _meta.delete('$_me/$key');
    } else {
      _meta.put('$_me/$key', value);
    }
    if (notify) notifyListeners();
  }

  static ThemeMode modeOf(Object? value) => switch (value) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  static Future<(String, ThemeMode)> look() async {
    final meta = await Hive.openBox<dynamic>('meta');
    return ((meta.get('lookAccent') ?? meta.get('accent')) as String? ?? 'rose', modeOf(meta.get('themeMode')));
  }

  ThemeMode get themeMode => modeOf(_meta.get('themeMode'));

  set themeMode(ThemeMode mode) {
    _meta.put('themeMode', mode.name);
    notifyListeners();
  }

  String get accent => _meta.get('accent') as String? ?? 'rose';

  set accent(String value) {
    _meta.put('accent', value);
    if (signedIn && profile.s('fav') != value) {
      update(profile, {'fav': value});
    } else {
      notifyListeners();
    }
  }

  void shareColour() {
    if (signedIn && profile.s('fav').isEmpty) update(profile, {'fav': accent});
  }

  String? get partnerColour {
    final v = partnerProfile?.s('fav') ?? '';
    return v.isEmpty ? null : v;
  }

  bool get usePartnerColour => account('partnerColour') == true;

  set usePartnerColour(bool on) => setAccount('partnerColour', on);

  String get themeAccent {
    final theirs = partnerColour;
    return usePartnerColour && !solo && theirs != null ? theirs : accent;
  }

  bool get onboarded => _meta.get('onboarded') == true;

  set onboarded(bool value) {
    _meta.put('onboarded', value);
    notifyListeners();
  }

  bool get notificationsOn => _meta.get('notifications') != false;

  set notificationsOn(bool value) {
    _meta.put('notifications', value);
    notifyListeners();
  }

  bool get hapticsOn => _meta.get('haptics') != false;

  set hapticsOn(bool value) {
    _meta.put('haptics', value);
    notifyListeners();
  }

  bool get setupDone => account('setup') == true;

  bool get isDemo => _me == 'demo';

  String get usage {
    final own = signedIn ? profile.s('usage') : '';
    if (own.isNotEmpty) return own;
    return _meta.get('usage') as String? ?? '';
  }

  bool get solo => usage == 'solo';

  set usage(String value) {
    _meta.put('usage', value);
    if (signedIn) {
      update(profile, {'usage': value});
    } else {
      notifyListeners();
    }
  }

  void adoptUsage() {
    final chosen = _meta.get('usage') as String? ?? '';
    if (signedIn && chosen.isNotEmpty && profile.s('usage').isEmpty) update(profile, {'usage': chosen});
  }

  Iterable<Item> all(String kind) => _items.values.where((i) => i.kind == kind && !i.deleted);

  List<Item> sorted(String kind, [int Function(Item a, Item b)? compare]) {
    final list = all(kind).toList();
    list.sort(compare ?? (a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Item? find(String id) {
    final item = _items[id];
    return item == null || item.deleted ? null : item;
  }

  int count(String kind) => all(kind).length;

  void _put(Item item) {
    _items[item.id] = item;
    _box?.put(item.id, jsonEncode(item.toJson()));
  }

  void _changed() {
    notifyListeners();
    onLocalChange?.call();
  }

  Item add(String kind, Map<String, dynamic> data, {String? id, String? author, bool onlyMe = false, DateTime? at}) {
    final now = DateTime.now();
    final item = Item(
      id: id ?? const Uuid().v4(),
      kind: kind,
      data: Map<String, dynamic>.from(data),
      author: author ?? _me,
      privateTo: onlyMe ? _me : null,
      createdAt: at ?? now,
      updatedAt: now,
      dirty: true,
    );
    _put(item);
    _changed();
    return item;
  }

  void update(Item item, Map<String, dynamic> changes, {bool? onlyMe}) {
    if (!signedIn || item.id.isEmpty) return;
    item.data = {...item.data, ...changes}..removeWhere((_, v) => v == null);
    if (onlyMe != null) item.privateTo = onlyMe ? _me : null;
    item.updatedAt = DateTime.now();
    item.dirty = true;
    _put(item);
    _changed();
  }

  void remove(Item item) {
    item.deleted = true;
    item.updatedAt = DateTime.now();
    item.dirty = true;
    _put(item);
    _changed();
  }

  void restore(Item item) {
    item.deleted = false;
    item.updatedAt = DateTime.now();
    item.dirty = true;
    _put(item);
    _changed();
  }

  List<Item> get dirtyItems => _items.values.where((i) => i.dirty).toList();

  void markClean(Map<String, DateTime> pushed) {
    for (final entry in pushed.entries) {
      final item = _items[entry.key];
      if (item != null && !item.updatedAt.isAfter(entry.value)) {
        item.dirty = false;
        _box?.put(item.id, jsonEncode(item.toJson()));
      }
    }
  }

  void markAllDirty() {
    for (final item in _items.values) {
      item.dirty = true;
      _box?.put(item.id, jsonEncode(item.toJson()));
    }
  }

  void mergeRemote(Iterable<Item> rows) {
    var touched = false;
    for (final remote in rows) {
      final local = _items[remote.id];
      if (local != null && local.dirty && local.updatedAt.isAfter(remote.updatedAt)) continue;
      remote.dirty = false;
      _put(remote);
      touched = true;
    }
    if (touched) notifyListeners();
  }

  static final _blank = Item(id: '', kind: Kind.profile, data: const {}, author: '', createdAt: DateTime(2000), updatedAt: DateTime(2000));

  Item get profile => _items[_me] ?? _blank;

  String get myName => signedIn ? profile.s('name') : '';

  String get myFirst => myName.trim().split(' ').first;

  String? get pairedPartnerId => account('partnerId') as String?;

  bool get paired => pairedPartnerId != null;

  String get partnerId => pairedPartnerId ?? placeholderPartner;

  Item? get partnerProfile {
    final real = find(partnerId);
    if (real != null && real.kind == Kind.profile) return real;
    final fallback = find(placeholderPartner);
    return fallback != null && fallback.kind == Kind.profile ? fallback : null;
  }

  Item ensurePartnerProfile() {
    final existing = partnerProfile;
    if (existing != null) return existing;
    return add(Kind.profile, {'name': ''}, id: placeholderPartner, author: placeholderPartner);
  }

  String get partnerName {
    if (!signedIn) return 'My partner';
    final nick = profile.s('nick').trim();
    if (nick.isNotEmpty) return nick;
    final own = partnerProfile?.s('name').trim() ?? '';
    return own.isNotEmpty ? own : 'My partner';
  }

  String get partnerFirst => partnerName == 'My partner' ? 'Partner' : partnerName.split(' ').first;

  bool isMine(Item item) => item.author == _me;

  String nameOf(String uid) => uid == _me ? (myFirst.isEmpty ? 'You' : myFirst) : partnerFirst;

  String other(String uid) => uid == _me ? partnerId : _me;

  DateTime? get since => find(coupleItem)?.t('since');

  set since(DateTime? value) {
    final existing = find(coupleItem);
    final data = {'since': value == null ? null : isoDay(value)};
    if (existing == null) {
      add(Kind.couple, data, id: coupleItem);
    } else {
      update(existing, data);
    }
  }

  int? get daysTogether {
    final s = since;
    if (s == null) return null;
    final d = daysBetween(s, DateTime.now());
    return d < 0 ? 0 : d;
  }

  List<Upcoming> upcomingDays() {
    final now = today;
    final out = <Upcoming>[];
    var hasAnniversary = false;
    for (final d in all(Kind.day)) {
      final date = d.date;
      if (date == null) continue;
      final yearly = d.b('yearly', true);
      final next = yearly ? nextYearly(date, now) : dayOf(date);
      if (!yearly && next.isBefore(now)) continue;
      if (d.type == 'anniversary') hasAnniversary = true;
      out.add(Upcoming(title: d.title, date: next, type: d.type, item: d));
    }
    final s = since;
    if (s != null) {
      final passed = daysBetween(s, now);
      var added = 0;
      for (final m in milestoneDays) {
        if (m < passed) continue;
        out.add(Upcoming(title: '$m days together', date: addDays(s, m), type: 'milestone', milestone: true));
        if (++added == 2) break;
      }
      if (!hasAnniversary) {
        final next = nextYearly(s, now);
        final years = next.year - s.year;
        if (years > 0) {
          out.add(Upcoming(title: '$years ${years == 1 ? 'year' : 'years'} together', date: next, type: 'anniversary', milestone: true));
        }
      }
    }
    out.sort((a, b) => a.date.compareTo(b.date));
    return out;
  }

  List<Item> pastDays() {
    final now = today;
    final list = all(Kind.day).where((d) {
      final date = d.date;
      return date != null && !d.b('yearly', true) && dayOf(date).isBefore(now);
    }).toList();
    list.sort((a, b) => b.date!.compareTo(a.date!));
    return list;
  }

  Upcoming? get nextDay {
    final list = upcomingDays();
    return list.isEmpty ? null : list.first;
  }

  List<Item> reminders({bool done = false}) {
    final list = all(Kind.reminder).where((r) => r.done == done).toList();
    list.sort((a, b) => (a.date ?? DateTime(9999)).compareTo(b.date ?? DateTime(9999)));
    return done ? list.reversed.toList() : list;
  }

  void completeReminder(Item reminder) {
    final repeat = reminder.s('repeat', 'none');
    final date = reminder.date;
    if (repeat == 'none' || date == null) {
      update(reminder, {'done': !reminder.done});
      return;
    }
    update(reminder, {'date': nextRepeat(date, repeat, DateTime.now()).toIso8601String()});
  }

  List<Alert> alerts({int limit = 48}) {
    final now = DateTime.now();
    final out = <Alert>[];
    for (final r in reminders()) {
      final date = r.date;
      if (date == null) continue;
      final at = nextRepeat(date, r.s('repeat', 'none'), now);
      if (!at.isAfter(now)) continue;
      out.add(Alert('r:${r.id}', r.title, r.s('note').isEmpty ? 'Reminder from Ourly' : r.s('note'), at));
    }
    for (final u in upcomingDays()) {
      final offsets = u.item == null || !u.item!.data.containsKey('remind') ? const [0, 1, 7] : u.item!.ints('remind');
      for (final o in offsets) {
        final at = DateTime(u.date.year, u.date.month, u.date.day - o, 9);
        if (!at.isAfter(now)) continue;
        out.add(
          Alert(
            'd:${u.key}:$o',
            o == 0 ? '${u.title} is today' : '${u.title} ${inDays(o)}',
            o == 0 ? 'Make it a good one.' : 'A little time to plan something lovely.',
            at,
          ),
        );
      }
    }
    for (final n in all(Kind.note)) {
      final open = n.t('openOn');
      if (open == null || isMine(n)) continue;
      final at = DateTime(open.year, open.month, open.day, 9);
      if (at.isAfter(now)) {
        out.add(Alert('n:${n.id}', 'A letter opens today', '${nameOf(n.author)} sealed it for you.', at));
      }
    }
    final gifts = facts(aboutPartner: true, category: 'gifts').length;
    if (gifts > 0 && !solo) {
      for (final u in upcomingDays()) {
        if (u.type != 'birthday' && u.type != 'anniversary') continue;
        final at = DateTime(u.date.year, u.date.month, u.date.day - 7, 10);
        if (!at.isAfter(now)) continue;
        out.add(
          Alert('gi:${u.key}', 'Gift ideas for ${u.title}', 'It is a week away. You saved $gifts ${gifts == 1 ? 'idea' : 'ideas'} for $partnerFirst.', at),
        );
      }
    }
    out.addAll(goalAlerts());
    out.sort((a, b) => a.at.compareTo(b.at));
    return out.take(limit).toList();
  }

  Item? moodOf(String uid) {
    Item? latest;
    for (final m in all(Kind.mood)) {
      final mine = m.author == _me;
      if ((uid == _me) != mine) continue;
      if (latest == null || m.createdAt.isAfter(latest.createdAt)) latest = m;
    }
    return latest;
  }

  void setMood(String mood, {String? author}) {
    add(Kind.mood, {'mood': mood}, author: author);
  }

  List<Item> recentPings({int limit = 6}) => sorted(Kind.ping).take(limit).toList();

  Item sendPing(String type, {String? author}) => add(Kind.ping, {'type': type}, author: author);

  bool capsuleSealed(Item note) {
    final open = note.t('openOn');
    return open != null && dayOf(open).isAfter(today);
  }

  Item? get pinnedNote {
    Item? best;
    for (final n in all(Kind.note)) {
      if (!n.b('pinned') || capsuleSealed(n)) continue;
      final better = best == null || (isMine(best) && !isMine(n)) || (isMine(best) == isMine(n) && n.createdAt.isAfter(best.createdAt));
      if (better) best = n;
    }
    return best;
  }

  String questionFor(DateTime day) {
    final list = Live.questions;
    return list[daysBetween(DateTime(2024, 1, 1), day).abs() % list.length];
  }

  Item? answerOf(String uid, DateTime day) {
    final key = isoDay(day);
    for (final a in all(Kind.answer)) {
      if (a.s('day') != key) continue;
      if ((uid == _me) == (a.author == _me)) return a;
    }
    return null;
  }

  void answer(String text, {DateTime? day, String? author}) {
    final d = day ?? DateTime.now();
    final existing = answerOf(author ?? _me, d);
    if (existing != null) {
      update(existing, {'text': text});
    } else {
      add(Kind.answer, {'day': isoDay(d), 'q': questionFor(d), 'text': text}, author: author);
    }
  }

  bool get hasPasscode => account('passHash') != null;

  bool get lockOnOpen => account('lockOnOpen') == true;

  set lockOnOpen(bool value) => setAccount('lockOnOpen', value);

  void setPasscode(String? code) {
    if (code == null) {
      setAccount('passHash', null, notify: false);
      setAccount('passSalt', null, notify: false);
      setAccount('lockOnOpen', null, notify: false);
      vaultOpen = false;
      locked = false;
    } else {
      final salt = newSalt();
      setAccount('passSalt', salt, notify: false);
      setAccount('passHash', hashSecret(code, salt), notify: false);
    }
    notifyListeners();
  }

  bool checkPasscode(String code) {
    final salt = account('passSalt') as String?;
    final hash = account('passHash') as String?;
    return salt != null && hash != null && hashSecret(code, salt) == hash;
  }

  void unlock() {
    locked = false;
    notifyListeners();
  }

  void lock() {
    if (!hasPasscode) return;
    vaultOpen = false;
    locked = lockOnOpen;
    notifyListeners();
  }

  void openVault(bool open) {
    vaultOpen = open;
    notifyListeners();
  }

  List<Item> moments({bool includeLocked = false}) {
    final list = all(Kind.moment).where((m) => includeLocked || !m.b('locked')).toList();
    list.sort((a, b) => (b.date ?? b.createdAt).compareTo(a.date ?? a.createdAt));
    return list;
  }

  List<Item> facts({required bool aboutPartner, String? category}) {
    final list = all(Kind.fact).where((f) {
      final target = isMine(f) ? !f.b('aboutMe') : f.b('aboutMe');
      if (target != aboutPartner) return false;
      return category == null || f.category == category;
    }).toList();
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  Item? activeGame(String game) {
    Item? latest;
    for (final g in all(Kind.game)) {
      if (g.s('game') != game) continue;
      if (latest == null || g.updatedAt.isAfter(latest.updatedAt)) latest = g;
    }
    return latest;
  }

  bool canMove(String turn) => turn == _me || !paired;

  int waitingGames() {
    if (!paired) return 0;
    var waiting = 0;
    for (final choice in games) {
      final g = activeGame(choice.id);
      if (g != null && g.s('status') == 'playing' && g.s('turn') == _me) waiting++;
    }
    return waiting;
  }

  Item? get latestDoodle {
    Item? latest;
    for (final d in all(Kind.doodle)) {
      if (latest == null || d.createdAt.isAfter(latest.createdAt)) latest = d;
    }
    return latest;
  }
}

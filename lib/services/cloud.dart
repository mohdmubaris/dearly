import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:provider/provider.dart' show SelectContext;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/config.dart';
import '../core/content.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/usage.dart';
import '../data/store.dart';
import 'media.dart';
import 'social.dart';

enum SyncState { off, signedOut, idle, syncing, error }

class Member {
  const Member(this.id, this.name);

  final String id;
  final String name;
}

class Announcement {
  const Announcement(this.id, this.title, this.body, this.level);

  final String id;
  final String title;
  final String body;
  final String level;
}

class Ticket {
  Ticket.fromRow(Map<String, dynamic> r)
    : id = r['id'] as String,
      subject = r['subject'] as String? ?? '',
      category = r['category'] as String? ?? '',
      status = r['status'] as String? ?? 'open',
      updatedAt = (DateTime.tryParse(r['updated_at'] as String? ?? '') ?? DateTime.now()).toLocal();

  final String id;
  final String subject;
  final String category;
  final String status;
  final DateTime updatedAt;

  bool get open => status == 'open' || status == 'pending';
}

class TicketMessage {
  TicketMessage.fromRow(Map<String, dynamic> r)
    : id = r['id'] as String,
      fromAdmin = r['from_admin'] as bool? ?? false,
      body = r['body'] as String? ?? '',
      createdAt = (DateTime.tryParse(r['created_at'] as String? ?? '') ?? DateTime.now()).toLocal();

  final String id;
  final bool fromAdmin;
  final String body;
  final DateTime createdAt;
}

class Cloud extends ChangeNotifier {
  Cloud(this.store, this.media);

  final Store store;
  final Media media;

  SyncState _state = SyncState.off;
  SyncState get state => _state;
  String? lastError;
  DateTime? lastSynced;
  String? coupleId;
  String? joinCode;
  List<Member> members = const [];
  List<Announcement> announcements = const [];
  Map<String, dynamic> features = const {};
  String maintenance = '';
  String minVersion = '';
  String supportEmail = '';
  String supportHours = '';
  bool suspended = false;

  Timer? _debounce;
  Timer? _periodic;
  RealtimeChannel? _channel;
  StreamSubscription<AuthState>? _authSub;
  bool _running = false;
  bool _again = false;
  bool _contentLoaded = false;
  String? _activeUid;

  static bool get on => AppConfig.cloud;

  SupabaseClient get _db => Supabase.instance.client;
  User? get user => on ? _db.auth.currentUser : null;
  bool get signedIn => user != null;
  String get email => user?.email ?? '';
  bool get paired => members.length > 1;

  bool feature(String key) => features[key] != false;

  bool get paused => maintenance.isNotEmpty || updateNeeded;

  bool get updateNeeded {
    int n(String v, int i) {
      final parts = v.split('.');
      return i < parts.length ? int.tryParse(parts[i]) ?? 0 : 0;
    }

    if (minVersion.isEmpty) return false;
    for (var i = 0; i < 3; i++) {
      final want = n(minVersion, i);
      final have = n(AppConfig.version, i);
      if (have != want) return have < want;
    }
    return false;
  }

  static String get platform {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.windows => 'windows',
      TargetPlatform.linux => 'linux',
      _ => 'unknown',
    };
  }

  static String get deviceName => switch (platform) {
    'web' => 'Web browser',
    'android' => 'Android device',
    'ios' => 'iPhone or iPad',
    'macos' => 'Mac',
    'windows' => 'Windows PC',
    'linux' => 'Linux PC',
    _ => 'This device',
  };

  String get deviceId {
    final existing = store.device('deviceId');
    if (existing is String && existing.isNotEmpty) return existing;
    final id = const Uuid().v4();
    store.setDevice('deviceId', id);
    return id;
  }

  static Future<void> bootstrap() async {
    if (!on) return;
    await Supabase.initialize(url: AppConfig.supabaseUrl, publishableKey: AppConfig.supabaseKey);
  }

  static String friendly(Object e) {
    if (e is AuthException && e.message.contains('provider is not enabled')) {
      return 'This way of signing in is not turned on yet. Use your email for now.';
    }
    if (e is AuthException) return e.message;
    if (e is PostgrestException) return e.message;
    final text = e.toString();
    if (text.contains('SocketException') || text.contains('ClientException') || text.contains('host lookup')) {
      return 'You are offline. Changes sync when you are back.';
    }
    return 'Something went wrong. Try again.';
  }

  Future<void> init() async {
    if (!on) {
      _setState(SyncState.off);
      return;
    }
    store.onLocalChange = _onLocalChange;
    _authSub = _db.auth.onAuthStateChange.listen((data) {
      switch (data.event) {
        case AuthChangeEvent.signedIn:
        case AuthChangeEvent.initialSession:
        case AuthChangeEvent.passwordRecovery:
          if (data.session != null) {
            unawaited(_onSignedIn());
          } else {
            unawaited(_onSignedOut());
          }
        case AuthChangeEvent.signedOut:
          unawaited(_onSignedOut());
        default:
          break;
      }
    });
    if (signedIn) {
      await _onSignedIn();
    } else {
      await _onSignedOut();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _periodic?.cancel();
    _authSub?.cancel();
    super.dispose();
  }

  void _setState(SyncState next) {
    _state = next;
    notifyListeners();
  }

  bool _isCloudAccount(String id) => id.isNotEmpty && id != 'demo' && !id.startsWith('local-');

  Future<void> _onSignedIn() async {
    final u = user;
    if (u == null || _activeUid == u.id) return;
    _activeUid = u.id;
    if (store.me != u.id) await store.useAccount(u.id);
    final meta = u.userMetadata ?? const <String, dynamic>{};
    var name = '${meta['name'] ?? meta['full_name'] ?? ''}'.trim();
    final given = Social.pendingName;
    Social.pendingName = '';
    if (name.isEmpty && given.isNotEmpty) {
      name = given;
      unawaited(_db.auth.updateUser(UserAttributes(data: {'name': given})).then<void>((_) {}, onError: (_) {}));
    }
    if (store.myName.isEmpty && name.isNotEmpty) store.update(store.profile, {'name': name});
    media
      ..uploader = ((path, bytes) async {
        await _db.storage.from('media').uploadBinary(path, bytes, fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
      })
      ..downloader = ((path) => _db.storage.from('media').download(path))
      ..remover = ((path) async {
        await _db.storage.from('media').remove([path]);
      });
    _periodic?.cancel();
    _periodic = Timer.periodic(const Duration(minutes: 3), (_) => sync());
    await sync();
  }

  Future<void> _onSignedOut() async {
    _periodic?.cancel();
    _debounce?.cancel();
    final channel = _channel;
    if (channel != null) {
      _channel = null;
      unawaited(_db.removeChannel(channel));
    }
    final previous = _activeUid;
    _activeUid = null;
    coupleId = null;
    joinCode = null;
    members = const [];
    announcements = const [];
    suspended = false;
    maintenance = '';
    minVersion = '';
    supportEmail = '';
    supportHours = '';
    features = const {};
    media
      ..uploader = null
      ..downloader = null
      ..remover = null
      ..folder = null;
    if (store.signedIn && (store.me == previous || _isCloudAccount(store.me))) await store.closeAccount();
    _setState(SyncState.signedOut);
  }

  void _onLocalChange() {
    if (signedIn) _soon(const Duration(milliseconds: 1200));
  }

  void _soon(Duration delay) {
    _debounce?.cancel();
    _debounce = Timer(delay, sync);
  }

  void onResume() {
    if (signedIn) unawaited(sync());
  }

  Future<void> sync() async {
    if (!on || !signedIn) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    _setState(SyncState.syncing);
    try {
      if (await _heartbeat()) {
        await _refreshConfig();
        if (suspended) {
          lastError = 'This account is paused. Message support for help.';
          _setState(SyncState.error);
        } else if (paused) {
          lastError = null;
          _setState(SyncState.idle);
        } else {
          await _ensureCouple();
          await _push();
          await _pull();
          await media.flush();
          await _refreshExtras();
          lastSynced = DateTime.now();
          lastError = null;
          _setState(SyncState.idle);
        }
      }
    } catch (e) {
      debugPrint('Sync: $e');
      lastError = friendly(e);
      _setState(SyncState.error);
    } finally {
      _running = false;
      if (_again) {
        _again = false;
        unawaited(sync());
      }
    }
  }

  Future<bool> _heartbeat() async {
    final uid = user!.id;
    final now = DateTime.now().toUtc().toIso8601String();
    final device = await _db.from('devices').select('revoked').eq('user_id', uid).eq('id', deviceId).maybeSingle();
    if (device?['revoked'] == true) {
      await signOut();
      return false;
    }
    final profile = await _db.from('profiles').select('status').eq('id', uid).maybeSingle();
    suspended = profile?['status'] == 'suspended';
    await _db.from('profiles').update({'last_seen': now, if (store.myName.isNotEmpty) 'display_name': store.myName}).eq('id', uid);
    await _db.from('devices').upsert({
      'user_id': uid,
      'id': deviceId,
      'name': deviceName,
      'platform': platform,
      'app_version': AppConfig.version,
      'last_seen': now,
    }, onConflict: 'user_id,id');
    return true;
  }

  Future<void> _ensureCouple() async {
    dynamic info = await _db.rpc('my_couple');
    if (info == null) {
      await _db.rpc('create_couple');
      info = await _db.rpc('my_couple');
    }
    if (info is! Map) throw Exception('No space found');
    final id = info['id'] as String;
    joinCode = info['join_code'] as String?;
    members = [for (final m in (info['members'] as List? ?? const []).whereType<Map>()) Member(m['user_id'] as String, m['display_name'] as String? ?? '')];
    final uid = user!.id;
    String? other;
    for (final m in members) {
      if (m.id != uid) other = m.id;
    }
    if (store.pairedPartnerId != other) store.setAccount('partnerId', other);
    if (coupleId != id) {
      coupleId = id;
      if (store.account('syncCouple') != id) {
        store.setAccount('syncCouple', id, notify: false);
        store.setAccount('cursor', null, notify: false);
        store.markAllDirty();
      }
      media.folder = id;
      _subscribe(id);
    }
  }

  void _subscribe(String couple) {
    final old = _channel;
    if (old != null) unawaited(_db.removeChannel(old));
    final filter = PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'couple_id', value: couple);
    void pull(PostgresChangePayload _) => _soon(const Duration(milliseconds: 300));
    _channel = _db.channel('dearly-$couple')
      ..onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: 'items', filter: filter, callback: pull)
      ..onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: 'couple_members', filter: filter, callback: pull)
      ..onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: 'announcements', callback: pull)
      ..onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: 'app_config', callback: pull)
      ..subscribe();
  }

  Future<void> _push() async {
    final couple = coupleId;
    if (couple == null) return;
    final dirty = store.dirtyItems;
    if (dirty.isEmpty) return;
    var sinceChanged = false;
    for (var i = 0; i < dirty.length; i += 200) {
      final chunk = dirty.skip(i).take(200).toList();
      final stamps = {for (final item in chunk) item.id: item.updatedAt};
      await _db.from('items').upsert([for (final item in chunk) item.toRow(couple)], onConflict: 'couple_id,id');
      store.markClean(stamps);
      if (chunk.any((item) => item.id == Store.coupleItem)) sinceChanged = true;
    }
    if (sinceChanged) {
      final since = store.since;
      try {
        await _db.from('couples').update({'started_on': since == null ? null : isoDay(since)}).eq('id', couple);
      } catch (_) {}
    }
  }

  Future<void> _pull() async {
    final couple = coupleId;
    if (couple == null) return;
    var cursor = store.account('cursor') as String?;
    while (true) {
      var query = _db.from('items').select().eq('couple_id', couple);
      if (cursor != null) query = query.gt('server_updated_at', cursor);
      final rows = await query.order('server_updated_at', ascending: true).limit(500);
      if (rows.isEmpty) break;
      store.mergeRemote(rows.map(Item.fromRow));
      cursor = rows.last['server_updated_at'] as String?;
      store.setAccount('cursor', cursor, notify: false);
      if (rows.length < 500) break;
    }
  }

  Future<void> _refreshExtras() async {
    try {
      final rows = await _db.from('announcements').select().eq('active', true).order('created_at', ascending: false).limit(5);
      final dismissed = (store.device('dismissed') as List? ?? const []).cast<String>();
      announcements = [
        for (final r in rows)
          if (!dismissed.contains(r['id']) && (r['audience'] == 'all' || (r['audience'] == 'paired') == paired))
            Announcement(r['id'] as String, r['title'] as String? ?? '', r['body'] as String? ?? '', r['level'] as String? ?? 'info'),
      ];
      if (!_contentLoaded) {
        await _loadContent();
        _contentLoaded = true;
      }
    } catch (e) {
      debugPrint('Extras: $e');
    }
  }

  Future<void> _refreshConfig() async {
    try {
      var pause = '';
      var version = '';
      var email = '';
      var hours = '';
      var switches = <String, dynamic>{};
      for (final row in await _db.from('app_config').select()) {
        final value = row['value'];
        if (value is! Map) continue;
        switch (row['key']) {
          case 'maintenance':
            if (value['on'] == true) {
              final message = (value['message'] as String? ?? '').trim();
              pause = message.isEmpty ? 'We are making a few improvements and will be back shortly.' : message;
            }
          case 'min_version':
            version = (value['value'] as String? ?? '').trim();
          case 'support':
            email = (value['email'] as String? ?? '').trim();
            hours = (value['hours'] as String? ?? '').trim();
          case 'features':
            switches = Map<String, dynamic>.from(value);
        }
      }
      maintenance = pause;
      minVersion = version;
      supportEmail = email;
      supportHours = hours;
      features = switches;
    } catch (e) {
      debugPrint('Config: $e');
    }
  }

  Future<void> _loadContent() async {
    final rows = await _db.from('content').select().eq('active', true).order('sort_order', ascending: true);
    final questions = <String>[];
    final ideas = <DateIdea>[];
    final decks = <String, List<String>>{};
    final pairs = <SyncPair>[];
    for (final r in rows) {
      final text = (r['text'] as String? ?? '').trim();
      final category = (r['category'] as String? ?? '').trim();
      switch (r['type']) {
        case 'question':
          if (text.isNotEmpty) questions.add(text);
        case 'date_idea':
          if (text.isNotEmpty) ideas.add(DateIdea(text, category.isEmpty ? 'Home' : category));
        case 'talk_card':
          if (text.isNotEmpty) decks.putIfAbsent(category.isEmpty ? 'Fun' : category, () => []).add(text);
        case 'sync':
          final a = (r['option_a'] as String? ?? '').trim();
          final b = (r['option_b'] as String? ?? '').trim();
          if (a.isNotEmpty && b.isNotEmpty) pairs.add(SyncPair(a, b));
      }
    }
    if (questions.isNotEmpty) Live.questions = questions.length >= 7 ? questions : [...dailyQuestions, ...questions];
    if (ideas.isNotEmpty) Live.ideas = ideas.length >= 8 ? ideas : [...dateIdeas, ...ideas];
    if (decks.isNotEmpty) Live.decks = {...talkDecks, ...decks};
    if (pairs.isNotEmpty) Live.pairs = pairs.length >= 8 ? pairs : [...syncPairs, ...pairs];
    final help = await _db.from('help_articles').select().eq('published', true).order('sort_order', ascending: true);
    if (help.isNotEmpty) {
      Live.faq = [for (final r in help) Faq(r['id'] as String, r['title'] as String? ?? '', r['body'] as String? ?? '', r['category'] as String? ?? '')];
    }
  }

  void dismiss(Announcement a) {
    final dismissed = (store.device('dismissed') as List? ?? const []).cast<String>().toList()..add(a.id);
    store.setDevice('dismissed', dismissed);
    announcements = announcements.where((x) => x.id != a.id).toList();
    notifyListeners();
  }

  Future<void> signIn(String email, String password) async {
    await _db.auth.signInWithPassword(email: email.trim(), password: password);
  }

  Future<bool> signUp(String name, String email, String password) async {
    final res = await _db.auth.signUp(email: email.trim(), password: password, data: {'name': name.trim()});
    return res.session != null;
  }

  Future<void> verifySignup(String email, String code) async {
    await _db.auth.verifyOTP(type: OtpType.signup, email: email.trim(), token: code.trim());
  }

  Future<void> resendSignup(String email) async {
    await _db.auth.resend(type: OtpType.signup, email: email.trim());
  }

  Future<void> sendReset(String email) => _db.auth.resetPasswordForEmail(email.trim());

  Future<void> finishReset(String email, String code, String password) async {
    await _db.auth.verifyOTP(type: OtpType.recovery, email: email.trim(), token: code.trim());
    await _db.auth.updateUser(UserAttributes(password: password));
  }

  Future<void> changePassword(String password) async {
    await _db.auth.updateUser(UserAttributes(password: password));
  }

  Future<void> signOut() async {
    try {
      await _db.from('devices').delete().eq('user_id', user!.id).eq('id', deviceId);
    } catch (_) {}
    await Social.signOut();
    try {
      await _db.auth.signOut();
    } catch (_) {
      await _db.auth.signOut(scope: SignOutScope.local);
    }
  }

  Future<void> deleteAccount() async {
    final uid = _activeUid;
    await _db.rpc('delete_my_account');
    try {
      await _db.auth.signOut(scope: SignOutScope.local);
    } catch (_) {}
    await _onSignedOut();
    if (uid != null) await store.wipeAccount(uid);
  }

  Future<String?> join(String code) async {
    try {
      await _db.rpc('join_couple', params: {'code': code.trim().toUpperCase()});
      coupleId = null;
      await sync();
      return lastError;
    } catch (e) {
      return friendly(e);
    }
  }

  Future<String?> leave() async {
    try {
      await _db.rpc('leave_couple');
      coupleId = null;
      members = const [];
      store.setAccount('partnerId', null);
      await sync();
      return lastError;
    } catch (e) {
      return friendly(e);
    }
  }

  Future<String?> newCode() async {
    try {
      final code = await _db.rpc('new_couple_code');
      if (code is String) joinCode = code;
      notifyListeners();
      return null;
    } catch (e) {
      return friendly(e);
    }
  }

  Future<List<Ticket>> tickets() async {
    final rows = await _db.from('support_tickets').select().eq('user_id', user!.id).order('updated_at', ascending: false);
    return rows.map(Ticket.fromRow).toList();
  }

  Future<Ticket> createTicket({required String subject, required String category, required String body}) async {
    final row = await _db
        .from('support_tickets')
        .insert({'subject': subject.trim(), 'category': category, 'email': email, 'device': '$deviceName · ${AppConfig.version}', 'source': 'app'})
        .select()
        .single();
    await _db.from('support_messages').insert({'ticket_id': row['id'], 'body': body.trim()});
    return Ticket.fromRow(row);
  }

  Future<List<TicketMessage>> messages(String ticketId) async {
    final rows = await _db.from('support_messages').select().eq('ticket_id', ticketId).order('created_at', ascending: true);
    return rows.map(TicketMessage.fromRow).toList();
  }

  Future<void> reply(String ticketId, String body) async {
    await _db.from('support_messages').insert({'ticket_id': ticketId, 'body': body.trim()});
  }
}

extension FeatureSwitch on BuildContext {
  bool feature(String key) {
    final allowed = select<Cloud, bool>((c) => c.feature(key));
    final solo = select<Store, bool>((s) => s.solo);
    return allowed && !(solo && Usage.soloOff.contains(key));
  }
}

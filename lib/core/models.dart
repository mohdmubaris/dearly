import 'package:material_ui/material_ui.dart';

class Kind {
  static const profile = 'profile';
  static const couple = 'couple';
  static const fact = 'fact';
  static const day = 'day';
  static const reminder = 'reminder';
  static const bucket = 'bucket';
  static const moment = 'moment';
  static const place = 'place';
  static const note = 'note';
  static const mood = 'mood';
  static const ping = 'ping';
  static const answer = 'answer';
  static const game = 'game';
  static const doodle = 'doodle';
  static const message = 'message';
  static const touch = 'touch';
  static const track = 'track';
  static const playlist = 'playlist';
  static const listen = 'listen';
  static const goal = 'goal';
  static const vision = 'vision';
  static const care = 'care';
  static const comfort = 'comfort';
  static const appreciation = 'appreciation';
}

class Item {
  Item({
    required this.id,
    required this.kind,
    required this.data,
    required this.author,
    required this.createdAt,
    required this.updatedAt,
    this.privateTo,
    this.deleted = false,
    this.dirty = false,
  });

  final String id;
  final String kind;
  Map<String, dynamic> data;
  String author;
  String? privateTo;
  DateTime createdAt;
  DateTime updatedAt;
  bool deleted;
  bool dirty;

  String s(String key, [String fallback = '']) {
    final v = data[key];
    return v is String ? v : fallback;
  }

  int i(String key, [int fallback = 0]) {
    final v = data[key];
    return v is num ? v.toInt() : fallback;
  }

  double? n(String key) {
    final v = data[key];
    return v is num ? v.toDouble() : null;
  }

  bool b(String key, [bool fallback = false]) {
    final v = data[key];
    return v is bool ? v : fallback;
  }

  DateTime? t(String key) {
    final v = data[key];
    return v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;
  }

  List<String> strings(String key) {
    final v = data[key];
    return v is List ? v.whereType<String>().toList() : <String>[];
  }

  List<int> ints(String key) {
    final v = data[key];
    return v is List ? v.whereType<num>().map((e) => e.toInt()).toList() : <int>[];
  }

  Map<String, dynamic> map(String key) {
    final v = data[key];
    return v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
  }

  String get title => s('title');
  String get text => s('text');
  String get category => s('category');
  String get type => s('type');
  DateTime? get date => t('date');
  bool get done => b('done');
  List<String> get photos => strings('photos');
  double? get lat => n('lat');
  double? get lng => n('lng');
  bool get hasLocation => lat != null && lng != null;
  bool get isPrivate => privateTo != null;

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind,
    'data': data,
    'author': author,
    'privateTo': privateTo,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'deleted': deleted,
    'dirty': dirty,
  };

  factory Item.fromJson(Map<String, dynamic> j) => Item(
    id: j['id'] as String,
    kind: j['kind'] as String? ?? '',
    data: Map<String, dynamic>.from(j['data'] as Map? ?? const {}),
    author: j['author'] as String? ?? '',
    privateTo: j['privateTo'] as String?,
    createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
    updatedAt: DateTime.tryParse(j['updatedAt'] as String? ?? '') ?? DateTime.now(),
    deleted: j['deleted'] as bool? ?? false,
    dirty: j['dirty'] as bool? ?? false,
  );

  Map<String, dynamic> toRow(String coupleId) => {
    'couple_id': coupleId,
    'id': id,
    'kind': kind,
    'data': data,
    'author': author,
    'private_to': privateTo,
    'created_at': createdAt.toUtc().toIso8601String(),
    'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted': deleted,
  };

  factory Item.fromRow(Map<String, dynamic> r) => Item(
    id: r['id'] as String,
    kind: r['kind'] as String? ?? '',
    data: Map<String, dynamic>.from(r['data'] as Map? ?? const {}),
    author: r['author'] as String? ?? '',
    privateTo: r['private_to'] as String?,
    createdAt: (DateTime.tryParse(r['created_at'] as String? ?? '') ?? DateTime.now()).toLocal(),
    updatedAt: (DateTime.tryParse(r['updated_at'] as String? ?? '') ?? DateTime.now()).toLocal(),
    deleted: r['deleted'] as bool? ?? false,
  );
}

class Choice {
  const Choice(this.id, this.label, this.icon, [this.hint = '']);
  final String id;
  final String label;
  final IconData icon;
  final String hint;
}

Choice choiceOf(List<Choice> all, String id) => all.firstWhere((c) => c.id == id, orElse: () => all.first);

const factCategories = [
  Choice('food', 'Favourite dishes', Icons.restaurant_rounded, 'Butter chicken'),
  Choice('drinks', 'Drinks and coffee', Icons.local_cafe_rounded, 'Iced latte, oat milk'),
  Choice('places', 'Favourite places', Icons.place_rounded, 'The rooftop café'),
  Choice('colors', 'Colours', Icons.palette_rounded, 'Lavender'),
  Choice('style', 'Dress colours and style', Icons.checkroom_rounded, 'Emerald silk dress'),
  Choice('sizes', 'Sizes', Icons.straighten_rounded, 'Ring 6'),
  Choice('flowers', 'Flowers', Icons.local_florist_rounded, 'White tulips'),
  Choice('music', 'Music', Icons.music_note_rounded, 'That song from our trip'),
  Choice('movies', 'Films and shows', Icons.movie_rounded, 'About Time'),
  Choice('gifts', 'Gift ideas', Icons.card_giftcard_rounded, 'The necklace from the market'),
  Choice('dislikes', 'Does not like', Icons.block_rounded, 'Coriander'),
  Choice('allergies', 'Allergies', Icons.health_and_safety_rounded, 'Peanuts'),
  Choice('love', 'Love language', Icons.volunteer_activism_rounded, 'Quality time'),
  Choice('little', 'Little things', Icons.auto_awesome_rounded, 'Hums while cooking'),
];

const swatchCategories = {'colors', 'style'};

const swatches = <int>[
  0xFFE8365D,
  0xFFF06292,
  0xFFF8BBD0,
  0xFFB4307C,
  0xFF8B5CF6,
  0xFFC5B3F5,
  0xFF2F7BF6,
  0xFF90CAF9,
  0xFF29C5E6,
  0xFF0FA37F,
  0xFFA5D6A7,
  0xFF6B8E23,
  0xFFFFC83D,
  0xFFFFB074,
  0xFFF2622E,
  0xFFC0392B,
  0xFF8D6E63,
  0xFFD7CCC8,
  0xFFFFFFFF,
  0xFFF5F0E6,
  0xFF9E9E9E,
  0xFF424242,
  0xFF111111,
  0xFF0B2545,
];

const dayTypes = [
  Choice('anniversary', 'Anniversary', Icons.favorite_rounded),
  Choice('birthday', 'Birthday', Icons.cake_rounded),
  Choice('first', 'A first', Icons.auto_awesome_rounded),
  Choice('trip', 'Trip', Icons.flight_takeoff_rounded),
  Choice('reunion', 'Reunion', Icons.waving_hand_rounded),
  Choice('custom', 'Other', Icons.event_rounded),
];

const repeats = [
  Choice('none', 'Once', Icons.looks_one_rounded),
  Choice('daily', 'Daily', Icons.today_rounded),
  Choice('weekly', 'Weekly', Icons.date_range_rounded),
  Choice('monthly', 'Monthly', Icons.calendar_month_rounded),
  Choice('yearly', 'Yearly', Icons.event_repeat_rounded),
];

const bucketCategories = [
  Choice('travel', 'Travel', Icons.flight_rounded),
  Choice('food', 'Food', Icons.restaurant_rounded),
  Choice('adventure', 'Adventure', Icons.terrain_rounded),
  Choice('home', 'Home', Icons.cottage_rounded),
  Choice('learn', 'Learn', Icons.school_rounded),
  Choice('romance', 'Romance', Icons.favorite_rounded),
];

const placeTypes = [
  Choice('memory', 'Been there', Icons.favorite_rounded),
  Choice('favourite', 'Favourite', Icons.star_rounded),
  Choice('wish', 'Want to go', Icons.flag_rounded),
];

const moods = [
  Choice('loved', 'Loved', Icons.favorite_rounded),
  Choice('happy', 'Happy', Icons.sentiment_very_satisfied_rounded),
  Choice('calm', 'Calm', Icons.spa_rounded),
  Choice('excited', 'Excited', Icons.celebration_rounded),
  Choice('missing', 'Missing you', Icons.nights_stay_rounded),
  Choice('tired', 'Tired', Icons.bedtime_rounded),
  Choice('stressed', 'Stressed', Icons.bolt_rounded),
  Choice('sad', 'Low', Icons.sentiment_dissatisfied_rounded),
];

String moodPhrase(String id) => switch (id) {
  'loved' => 'feels loved',
  'happy' => 'is happy',
  'calm' => 'feels calm',
  'excited' => 'is excited',
  'missing' => 'is missing you',
  'tired' => 'is tired',
  'stressed' => 'is stressed',
  'sad' => 'feels low',
  _ => 'checked in',
};

const pings = [
  Choice('heart', 'Heart', Icons.favorite_rounded),
  Choice('hug', 'Hug', Icons.volunteer_activism_rounded),
  Choice('kiss', 'Kiss', Icons.emoji_emotions_rounded),
  Choice('thinking', 'Thinking of you', Icons.bubble_chart_rounded, 'Thinking'),
];

const games = [
  Choice('tictac', 'Tic-tac-hearts', Icons.grid_3x3_rounded, 'Get three hearts in a row to win'),
  Choice('four', 'Four in a row', Icons.view_week_rounded, 'Drop pieces and line up four'),
  Choice('memory', 'Memory match', Icons.style_rounded, 'Turn cards over and find the pairs'),
  Choice('sync', 'Same answer?', Icons.join_inner_rounded, 'Both pick this or that, then see if you match'),
  Choice('quiz', 'Know me quiz', Icons.psychology_rounded, 'Questions made from what you have noted'),
  Choice('slide', 'Photo puzzle', Icons.extension_rounded, 'Slide the pieces to rebuild your photo'),
  Choice('cards', 'Questions to ask', Icons.forum_rounded, 'Cards with good things to talk about'),
  Choice('spinner', 'Date idea picker', Icons.casino_rounded, 'Spin a wheel to choose what to do'),
  Choice('doodle', 'Draw and send', Icons.draw_rounded, 'Draw something and send it'),
];

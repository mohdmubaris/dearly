import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/shops.dart';
import 'store.dart';

class CareStatus {
  static const open = 'open';
  static const onWay = 'onway';
  static const done = 'done';
}

const careWindow = Duration(hours: 24);

const careFeelings = <Choice>[
  Choice('cramps', 'Period cramps', Icons.water_drop_rounded),
  Choice('tired', 'Tired', Icons.bedtime_rounded),
  Choice('sick', 'Not well', Icons.sick_rounded),
  Choice('sad', 'Sad', Icons.sentiment_dissatisfied_rounded),
  Choice('stressed', 'Stressed', Icons.bolt_rounded),
  Choice('hungry', 'Hungry', Icons.restaurant_rounded),
  Choice('craving', 'Craving something', Icons.icecream_rounded),
];

const careWants = <Choice>[
  Choice('chocolate', 'Chocolate', Icons.cookie_rounded),
  Choice('sweets', 'Sweets', Icons.cake_rounded),
  Choice('comfort', 'Comfort food', Icons.ramen_dining_rounded),
  Choice('coffee', 'Coffee or tea', Icons.local_cafe_rounded),
  Choice('flowers', 'Flowers', Icons.local_florist_rounded),
  Choice('medicine', 'Medicine', Icons.medication_rounded),
  Choice('hotwater', 'Hot water bottle', Icons.local_fire_department_rounded),
  Choice('surprise', 'Surprise me', Icons.redeem_rounded),
];

String feelingPhrase(String feeling) => switch (feeling) {
  'cramps' => 'has period cramps',
  'tired' => 'is tired',
  'sick' => 'is not feeling well',
  'sad' => 'is feeling sad',
  'stressed' => 'is stressed',
  'hungry' => 'is hungry',
  'craving' => 'is craving something',
  _ => 'could use some care',
};

String wantPhrase(String want) => switch (want) {
  'chocolate' => 'chocolate',
  'sweets' => 'something sweet',
  'comfort' => 'some comfort food',
  'coffee' => 'a coffee or tea',
  'flowers' => 'flowers',
  'medicine' => 'some medicine',
  'hotwater' => 'a hot water bottle',
  'surprise' => 'a little surprise',
  _ => 'a treat',
};

String wantQuery(String want) => switch (want) {
  'chocolate' => 'chocolate',
  'sweets' => 'sweets',
  'comfort' => 'comfort food',
  'coffee' => 'coffee',
  'flowers' => 'flowers',
  'medicine' => 'pain relief',
  'hotwater' => 'hot water bottle',
  'surprise' => 'gift',
  _ => '',
};

String joinWords(List<String> words) {
  if (words.isEmpty) return '';
  if (words.length == 1) return words.first;
  return '${words.sublist(0, words.length - 1).join(', ')} and ${words.last}';
}

String careLine(Item item, String name) {
  final feeling = feelingPhrase(item.s('feeling'));
  final wants = item.strings('wants').map(wantPhrase).toList();
  if (wants.isEmpty) return '$name $feeling and could use a little love';
  return '$name $feeling and would love ${joinWords(wants)}';
}

String careQuery(Item item) {
  for (final want in item.strings('wants')) {
    final q = wantQuery(want);
    if (q.isNotEmpty) return q;
  }
  return '';
}

final shopRegionVersion = ValueNotifier<int>(0);

extension CareStore on Store {
  bool careActive(Item item) => item.s('status', CareStatus.open) != CareStatus.done && DateTime.now().difference(item.createdAt) < careWindow;

  Item? _latestCare({required bool mine}) {
    Item? latest;
    for (final item in all(Kind.care)) {
      if (isMine(item) != mine || !careActive(item)) continue;
      if (latest == null || item.createdAt.isAfter(latest.createdAt)) latest = item;
    }
    return latest;
  }

  Item? get openCareFromPartner => _latestCare(mine: false);

  Item? get myOpenCare => _latestCare(mine: true);

  List<Item> pastCare({int limit = 12}) {
    final active = {openCareFromPartner?.id, myOpenCare?.id};
    return sorted(Kind.care).where((i) => !active.contains(i.id)).take(limit).toList();
  }

  Item askForCare({required String feeling, List<String> wants = const [], String note = ''}) {
    final current = myOpenCare;
    if (current != null) closeCare(current);
    final text = note.trim();
    return add(Kind.care, {'feeling': feeling, 'wants': wants, if (text.isNotEmpty) 'note': text, 'status': CareStatus.open});
  }

  void markOnTheWay(Item item, [String note = '']) {
    final text = note.trim();
    update(item, {'status': CareStatus.onWay, 'onWayAt': DateTime.now().toIso8601String(), 'onWayNote': text.isEmpty ? null : text});
  }

  void closeCare(Item item) {
    update(item, {'status': CareStatus.done, 'doneAt': DateTime.now().toIso8601String()});
  }

  List<Item> _comfort({required bool mine}) => sorted(Kind.comfort, (a, b) => a.createdAt.compareTo(b.createdAt)).where((i) => isMine(i) == mine).toList();

  List<Item> get myComfort => _comfort(mine: true);

  List<Item> get partnerComfort => _comfort(mine: false);

  Item addComfort(String text, {String shop = ''}) => add(Kind.comfort, {'text': text.trim(), 'shop': shop});

  void editComfort(Item item, {required String text, String shop = ''}) {
    update(item, {'text': text.trim(), 'shop': shop});
  }

  String? get shopRegionPick {
    final value = device('shopRegion');
    return value is String && regionById(value) != null ? value : null;
  }

  ShopRegion get shopRegion => regionById(shopRegionPick) ?? regionFor(deviceCountry());

  void setShopRegion(String? id) {
    setDevice('shopRegion', id);
    shopRegionVersion.value++;
  }
}

void seedCare(Store store) {
  const p = Store.placeholderPartner;
  final now = DateTime.now();
  DateTime daysAgo(int days, [int hour = 19]) {
    final d = now.subtract(Duration(days: days));
    return DateTime(d.year, d.month, d.day, hour, 10);
  }

  store.add(Kind.comfort, {'shop': 'talabat', 'text': 'The chicken soup from Leila'}, author: p, at: daysAgo(30));
  store.add(Kind.comfort, {'shop': 'noon', 'text': 'Lindt sea salt dark chocolate'}, author: p, at: daysAgo(29));
  store.add(Kind.comfort, {'shop': 'talabat', 'text': 'Iced Spanish latte, extra shot'}, author: p, at: daysAgo(21));
  store.add(Kind.comfort, {'shop': 'amazon-ae', 'text': 'The big bag of salted caramel popcorn'}, at: daysAgo(25));

  store.add(
    Kind.care,
    {
      'feeling': 'sick',
      'wants': ['comfort', 'medicine'],
      'note': 'Think I caught your cold',
      'status': CareStatus.done,
      'onWayAt': daysAgo(18, 20).toIso8601String(),
      'onWayNote': 'Soup and tissues, 40 minutes',
      'doneAt': daysAgo(18, 21).toIso8601String(),
    },
    author: p,
    at: daysAgo(18),
  );
  store.add(Kind.care, {
    'feeling': 'stressed',
    'wants': ['coffee', 'sweets'],
    'status': CareStatus.done,
    'onWayAt': daysAgo(9, 15).toIso8601String(),
    'onWayNote': 'Something sweet is coming your way',
    'doneAt': daysAgo(9, 16).toIso8601String(),
  }, at: daysAgo(9, 14));

  store.add(
    Kind.care,
    {
      'feeling': 'cramps',
      'wants': ['chocolate', 'hotwater'],
      'note': 'Long day, cramps are bad',
      'status': CareStatus.open,
    },
    author: p,
    at: now.subtract(const Duration(minutes: 40)),
  );
}

import 'dart:math' as math;

import '../core/dates.dart';
import '../core/models.dart';
import '../screens/avatar.dart';
import 'care.dart';
import 'chat.dart';
import 'dreams.dart';
import 'music.dart';
import 'store.dart';

void seedDemo(Store store) {
  final now = DateTime.now();
  const p = Store.placeholderPartner;
  DateTime ago(int days, [int hour = 12]) => DateTime(now.year, now.month, now.day - days, hour);
  DateTime ahead(int days, [int hour = 9]) => DateTime(now.year, now.month, now.day + days, hour);

  store.update(store.profile, {'name': 'Adam', 'city': 'Dubai', 'lat': 25.2048, 'lng': 55.2708, 'offset': 14400});
  store.update(store.ensurePartnerProfile(), {'name': 'Maya', 'city': 'London', 'lat': 51.5072, 'lng': -0.1276, 'offset': 0, 'fav': 'lilac'});
  final since = ago(1204);
  store.since = since;

  void fact(String category, String text, {int? color, bool onlyMe = false, String? author, bool aboutMe = false}) {
    store.add(Kind.fact, {'category': category, 'text': text, 'color': ?color, if (aboutMe) 'aboutMe': true}, author: author, onlyMe: onlyMe);
  }

  fact('food', 'Butter chicken with garlic naan');
  fact('food', 'Pistachio gelato');
  fact('food', 'Lemon cake, the family recipe');
  fact('drinks', 'Iced oat latte, one sugar');
  fact('drinks', 'Mint lemonade');
  fact('places', 'Columbia Road flower market');
  fact('places', 'The rooftop at Al Seef');
  fact('colors', 'Lavender', color: 0xFFC5B3F5);
  fact('colors', 'Emerald', color: 0xFF0FA37F);
  fact('style', 'Emerald silk dress', color: 0xFF0FA37F);
  fact('style', 'Cream knit and gold hoops', color: 0xFFF5F0E6);
  fact('sizes', 'Ring 6');
  fact('sizes', 'Shoes EU 38');
  fact('sizes', 'Dress UK 8');
  fact('flowers', 'White tulips');
  fact('flowers', 'Peonies in May');
  fact('music', 'Anything by Hozier');
  fact('music', 'Old film songs on Sundays');
  fact('movies', 'About Time');
  fact('movies', 'Every Studio Ghibli film');
  fact('gifts', 'The gold necklace from the market stall', onlyMe: true);
  fact('gifts', 'A film camera', onlyMe: true);
  fact('gifts', 'Pottery class for two', onlyMe: true);
  fact('dislikes', 'Coriander');
  fact('dislikes', 'Running late');
  fact('allergies', 'Peanuts');
  fact('love', 'Quality time');
  fact('little', 'Hums while cooking');
  fact('little', 'Steals the blanket');
  fact('food', 'Shawarma at midnight', author: p);
  fact('drinks', 'Karak chai, extra strong', author: p);
  fact('sizes', 'Shirt M', author: p);
  fact('little', 'Falls asleep in every film', author: p);
  fact('colors', 'Navy', color: 0xFF0B2545, aboutMe: true);
  fact('music', 'Late night jazz', aboutMe: true);

  final birthday = ahead(12);
  store.add(Kind.day, {'title': 'Maya\'s birthday', 'type': 'birthday', 'date': isoDay(DateTime(1998, birthday.month, birthday.day)), 'yearly': true});
  store.add(Kind.day, {'title': 'Our anniversary', 'type': 'anniversary', 'date': isoDay(since), 'yearly': true});
  store.add(Kind.day, {'title': 'Reunion in London', 'type': 'reunion', 'date': isoDay(ahead(23)), 'yearly': false});
  store.add(Kind.day, {'title': 'First trip together', 'type': 'trip', 'date': isoDay(ago(900)), 'yearly': false});
  store.add(Kind.day, {'title': 'First I love you', 'type': 'first', 'date': isoDay(ago(1100)), 'yearly': true});

  store.add(Kind.reminder, {'title': 'Call Maya before the interview', 'date': ahead(1, 8).toIso8601String(), 'repeat': 'none'});
  store.add(Kind.reminder, {'title': 'Book flights to London', 'date': ahead(3, 18).toIso8601String(), 'repeat': 'none'});
  store.add(Kind.reminder, {'title': 'Order white tulips', 'date': ahead(10, 10).toIso8601String(), 'repeat': 'none'}, onlyMe: true);
  store.add(Kind.reminder, {
    'title': 'Sunday video call',
    'date': ahead((7 - now.weekday) % 7 == 0 ? 7 : (7 - now.weekday) % 7, 19).toIso8601String(),
    'repeat': 'weekly',
  });
  store.add(Kind.reminder, {'title': 'Post the birthday card', 'date': ago(4, 10).toIso8601String(), 'repeat': 'none', 'done': true});

  void bucket(String category, String title, {bool done = false, int doneAgo = 0}) {
    store.add(Kind.bucket, {'title': title, 'category': category, if (done) 'done': true, if (done) 'doneAt': ago(doneAgo).toIso8601String()});
  }

  bucket('travel', 'See the northern lights');
  bucket('travel', 'Road trip through Scotland');
  bucket('food', 'Cook a three-course dinner together', done: true, doneAgo: 60);
  bucket('food', 'Find the best ramen in London');
  bucket('adventure', 'Watch a sunrise from a mountain', done: true, doneAgo: 210);
  bucket('adventure', 'Learn to scuba dive');
  bucket('home', 'Build a blanket fort cinema', done: true, doneAgo: 400);
  bucket('learn', 'Take a pottery class');
  bucket('romance', 'Write letters to open in five years');
  bucket('romance', 'Dance in the rain', done: true, doneAgo: 520);

  void place(String title, String type, double lat, double lng, [String note = '']) {
    store.add(Kind.place, {'title': title, 'type': type, 'lat': lat, 'lng': lng, 'note': note});
  }

  place('Where we met', 'memory', 51.5308, -0.1238, 'King\'s Cross, platform 9');
  place('First date', 'memory', 51.5246, -0.0780, 'Three hours over chai');
  place('Flower market', 'favourite', 51.5296, -0.0700, 'Sunday mornings');
  place('Miradouro da Graça', 'memory', 38.7169, -9.1306, 'Lisbon at sunset');
  place('Al Seef rooftop', 'favourite', 25.2637, 55.3040, 'The favourite view in Dubai');
  place('Tromsø', 'wish', 69.6492, 18.9553, 'Northern lights');
  place('Kyoto in spring', 'wish', 35.0116, 135.7681, 'Cherry blossom season');

  void moment(int daysAgo, String title, String text, {String place = '', bool fav = false, bool locked = false}) {
    store.add(Kind.moment, {
      'title': title,
      'text': text,
      'date': isoDay(ago(daysAgo)),
      'place': place,
      if (fav) 'fav': true,
      if (locked) 'locked': true,
    }, at: ago(daysAgo));
  }

  moment(1204, 'The day we met', 'A delayed train, one free seat and three hours of talking.', place: 'King\'s Cross', fav: true);
  moment(900, 'First trip together', 'Lisbon. Far too many custard tarts.', place: 'Lisbon');
  moment(420, 'The move to Dubai', 'The hardest goodbye at the airport.');
  moment(200, 'Surprise visit', 'Opened the door and the screaming started.', place: 'London', fav: true);
  moment(35, 'Desert stargazing', 'Counted eleven shooting stars on the call.', place: 'Al Qudra');
  moment(6, 'Four-hour video call', 'Cooked the same pasta in two kitchens.');
  moment(
    daysBetween(DateTime(now.year - 1, now.month, now.day), now),
    'Picnic in the rain',
    'We stayed anyway. Soggy sandwiches, best afternoon.',
    place: 'Regent\'s Park',
  );
  moment(300, 'Our song, annotated', 'Every line and what it means to us.', locked: true);

  store.add(
    Kind.note,
    {'text': 'Counting the days until London. Bring the grey hoodie.', 'pinned': true},
    author: p,
    at: now.subtract(const Duration(hours: 20)),
  );
  store.add(Kind.note, {'text': 'Proud of you for today. You were brilliant.'}, at: ago(3));
  store.add(Kind.note, {'text': 'By the time you read this we will be on the same sofa.', 'openOn': isoDay(ahead(23))}, author: p, at: ago(2));
  store.add(Kind.note, {'text': 'Remember the train? Best delay of my life.', 'openOn': isoDay(ago(10))}, at: ago(40));

  store.add(Kind.mood, {'mood': 'happy'}, at: now.subtract(const Duration(hours: 3)));
  store.add(Kind.mood, {'mood': 'missing'}, author: p, at: now.subtract(const Duration(hours: 2)));
  store.add(Kind.ping, {'type': 'heart'}, at: now.subtract(const Duration(hours: 5)));
  store.add(Kind.ping, {'type': 'hug'}, author: p, at: now.subtract(const Duration(hours: 2)));

  final yesterday = ago(1);
  const streakAnswers = [
    ('Your laugh when the cat fell off the sofa.', 'The way you hum when you cook.'),
    ('Sunday pancakes, even over video.', 'That you remembered my meeting.'),
    ('The playlist you made me.', 'Falling asleep on the call.'),
  ];
  for (var d = 2; d <= 4; d++) {
    final day = ago(d);
    store.add(Kind.answer, {'day': isoDay(day), 'q': store.questionFor(day), 'text': streakAnswers[d - 2].$1}, at: day);
    store.add(Kind.answer, {'day': isoDay(day), 'q': store.questionFor(day), 'text': streakAnswers[d - 2].$2}, author: p, at: day);
  }
  final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
  store.add(Kind.appreciation, {'week': isoDay(monday), 'text': 'How you stayed up late to help me finish the slides.'}, author: p, at: ago(1));
  store.add(Kind.answer, {'day': isoDay(yesterday), 'q': store.questionFor(yesterday), 'text': 'Hearing your voice note on the way to work.'}, at: yesterday);
  store.add(Kind.answer, {'day': isoDay(yesterday), 'q': store.questionFor(yesterday), 'text': 'The photo you sent of the sunset.'}, author: p, at: yesterday);
  store.add(Kind.answer, {'day': isoDay(now), 'q': store.questionFor(now), 'text': 'Your terrible joke at breakfast. Still laughing.'}, author: p);

  store.add(Kind.game, {
    'game': 'tictac',
    'status': 'playing',
    'board': [1, 0, 0, 0, 2, 0, 0, 0, 1],
    'p1': p,
    'p2': store.me,
    'turn': store.me,
    'winner': '',
  });
  store.add(Kind.game, {'game': 'quiz', 'status': 'done', 'score': 6, 'total': 8});

  final heart = <double>[];
  for (var i = 0; i <= 60; i++) {
    final t = i / 60 * 2 * math.pi;
    final x = 16 * math.pow(math.sin(t), 3);
    final y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t);
    heart
      ..add(double.parse((0.5 + x / 44).toStringAsFixed(4)))
      ..add(double.parse((0.46 - y / 44).toStringAsFixed(4)));
  }
  store.add(
    Kind.doodle,
    {
      'strokes': [
        {'c': 0xFFE8365D, 'w': 6.0, 'p': heart},
      ],
    },
    author: p,
    at: now.subtract(const Duration(hours: 9)),
  );

  seedAvatars(store);
  seedCare(store);
  seedChat(store);
  seedDreams(store);
  seedMusic(store);
}

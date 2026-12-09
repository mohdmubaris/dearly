import 'package:material_ui/material_ui.dart';

class Usage {
  static const solo = 'solo';
  static const together = 'together';

  static const soloOff = {'taps', 'moods', 'question', 'notes', 'capsules', 'doodles', 'pairing', 'duo', 'aboutMe'};

  static const duoGames = {'tictac', 'four', 'memory', 'sync'};

  static String title(String mode) => mode == solo ? 'Just me' : 'Both of us';

  static String summary(String mode, String partner) =>
      mode == solo ? 'A private notebook about $partner. Only you use Ourly.' : 'You and $partner both use Ourly and share it.';

  static List<(IconData, String)> features(String mode, {required bool sync}) => mode == solo
      ? const [
          (Icons.favorite_rounded, 'Their favourites, sizes and gift ideas'),
          (Icons.event_rounded, 'Birthdays and special days, with reminders'),
          (Icons.place_rounded, 'Places they love, on a map'),
          (Icons.photo_library_rounded, 'Moments, dreams and a locked vault'),
          (Icons.psychology_rounded, 'A quiz to test how well you know them'),
          (Icons.visibility_off_rounded, 'Private to you. They never get an invite.'),
        ]
      : [
          (Icons.done_all_rounded, 'Everything in Just me'),
          (Icons.mail_rounded, 'Love notes and letters that open later'),
          (Icons.chat_bubble_rounded, 'Chat, touch and care when one of you needs it'),
          (Icons.touch_app_rounded, 'Love taps, moods and a daily question'),
          (Icons.headphones_rounded, 'Music and shows you can enjoy together'),
          (Icons.sports_esports_rounded, 'Games for two and doodles'),
          sync ? (Icons.sync_rounded, 'Both phones stay in sync') : (Icons.people_rounded, 'Share one device and take turns'),
        ];
}

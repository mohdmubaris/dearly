const dailyQuestions = [
  'What small thing made you smile today?',
  'What is your favourite memory of us so far?',
  'What is one thing I do that makes you feel loved?',
  'Where would you take me if we left tomorrow morning?',
  'Which song reminds you of us?',
  'What did you first notice about me?',
  'What is a tiny habit of mine you secretly like?',
  'What would a perfect lazy Sunday together look like?',
  'What is something new you want us to try this year?',
  'When did you last feel really proud of us?',
  'What meal should we learn to cook together?',
  'What is one thing you want more of in our days?',
  'Which trip of ours would you repeat exactly as it was?',
  'What is a dream you have not told me about yet?',
  'What is the kindest thing someone did for you this week?',
  'How can I make tomorrow a little easier for you?',
  'What film should we watch next, and why?',
  'What is your favourite photo of us?',
  'What do you want our home to feel like?',
  'What is a tradition you would love us to start?',
  'What made you laugh the hardest with me?',
  'What is something you admire about how I handle things?',
  'If we had a free weekend and no phones, what would we do?',
  'What are you looking forward to most this month?',
  'What is one place that feels like ours?',
  'What is a compliment you have been meaning to give me?',
  'What is something you learned about love from your family?',
  'What is the best gift you have ever received?',
  'What is a skill you would like us to learn together?',
  'What does a good goodbye look like for you?',
  'What is one worry I could help you carry?',
  'What is your favourite way to be comforted?',
  'Which season suits us best?',
  'What would you name a book about us?',
  'What is the bravest thing you have done for love?',
  'What is one thing you want us to celebrate more?',
  'What scent reminds you of me?',
  'What is something small I could do more often?',
  'How do you know when I am happy?',
  'What are three words for how you feel about us today?',
];

class DateIdea {
  const DateIdea(this.text, this.tag);
  final String text;
  final String tag;
}

const dateIdeas = [
  DateIdea('Cook a dish neither of you has made before', 'Home'),
  DateIdea('Sunset walk, phones in pockets', 'Outside'),
  DateIdea('Recreate your first date', 'Outside'),
  DateIdea('Build a blanket fort and watch a film', 'Home'),
  DateIdea('Visit a market and pick dinner together', 'Outside'),
  DateIdea('Write each other a letter, then swap', 'Home'),
  DateIdea('Find the best dessert within walking distance', 'Outside'),
  DateIdea('Stargaze with a flask of something warm', 'Outside'),
  DateIdea('Board game night with a silly prize', 'Home'),
  DateIdea('Take a class together: pottery, dance or cooking', 'Outside'),
  DateIdea('Make a playlist for each other and listen in the dark', 'Home'),
  DateIdea('Picnic somewhere with a view', 'Outside'),
  DateIdea('Plan a trip you will take one day, hotels and all', 'Home'),
  DateIdea('Breakfast for dinner, pyjamas required', 'Home'),
  DateIdea('Go to a bookshop and choose a book for each other', 'Outside'),
  DateIdea('Photo walk: ten photos of each other', 'Outside'),
  DateIdea('Watch the same film at the same time on a call', 'Far apart'),
  DateIdea('Cook the same recipe over video', 'Far apart'),
  DateIdea('Send each other a surprise delivery', 'Far apart'),
  DateIdea('Play three games in Ourly, loser plans the next date', 'Far apart'),
  DateIdea('Fall asleep on a call', 'Far apart'),
  DateIdea('Take a virtual museum tour together', 'Far apart'),
  DateIdea('Try a new café and rate it out of ten', 'Outside'),
  DateIdea('Look through old photos and tell the stories', 'Home'),
];

const talkDecks = <String, List<String>>{
  'Fun': [
    'What is the most ridiculous thing we have ever laughed about?',
    'If we opened a tiny shop together, what would we sell?',
    'Which animal would each of us be?',
    'What would our couple superpower be?',
    'What is your most irrational food opinion?',
    'Which of us would survive longer on a desert island?',
    'What is a song you pretend not to like?',
    'What would we be famous for?',
  ],
  'Deep': [
    'When do you feel most yourself around me?',
    'What is something you are still learning to say out loud?',
    'What did you need as a child that you give yourself now?',
    'What does feeling safe with someone mean to you?',
    'What is one fear I can help make smaller?',
    'What is a moment you felt truly understood by me?',
    'What do you want to be remembered for?',
    'What is something you forgave yourself for?',
  ],
  'Dreams': [
    'Where do you see us waking up five years from now?',
    'What is one thing on your list you are scared to start?',
    'What would you do with a year off?',
    'What kind of old couple do you want us to be?',
    'What is a place you want to see before you are forty?',
    'What would our dream home have that most homes do not?',
    'What is a project we could build together?',
    'What does success look like for you this year?',
  ],
  'Us': [
    'What is your favourite thing we do together?',
    'When did you know this was something real?',
    'What is one thing we do better than most couples?',
    'What should we never stop doing?',
    'What is a disagreement that made us closer?',
    'How have I changed you for the better?',
    'What is our best inside joke?',
    'What do you want our next chapter to be about?',
  ],
  'Far apart': [
    'What part of your day do you most wish I could see?',
    'What will be the first thing we do when we meet?',
    'What makes the distance feel smaller?',
    'What is a routine we could share from two places?',
    'What do you miss that surprised you?',
    'What should I send you this week?',
    'What does a good call with me look like?',
    'What is something about your city I should experience?',
  ],
};

class SyncPair {
  const SyncPair(this.a, this.b);
  final String a;
  final String b;
}

const syncPairs = [
  SyncPair('Beach', 'Mountains'),
  SyncPair('Night in', 'Night out'),
  SyncPair('Coffee', 'Tea'),
  SyncPair('Sunrise', 'Sunset'),
  SyncPair('Text', 'Call'),
  SyncPair('Sweet', 'Savoury'),
  SyncPair('Plan it', 'Wing it'),
  SyncPair('City break', 'Cabin in the woods'),
  SyncPair('Cook together', 'Order in'),
  SyncPair('Road trip', 'Flight'),
  SyncPair('Big party', 'Dinner for two'),
  SyncPair('Film', 'Series'),
  SyncPair('Early bird', 'Night owl'),
  SyncPair('Dance', 'Sing'),
  SyncPair('Surprise', 'No surprises'),
  SyncPair('Summer', 'Winter'),
  SyncPair('Window seat', 'Aisle seat'),
  SyncPair('Photos', 'Just be there'),
  SyncPair('Rain', 'Sun'),
  SyncPair('Breakfast', 'Dinner'),
  SyncPair('Museum', 'Concert'),
  SyncPair('Handwritten note', 'Voice note'),
  SyncPair('Pancakes', 'Waffles'),
  SyncPair('Cat', 'Dog'),
];

class Faq {
  const Faq(this.id, this.title, this.body, this.category);
  final String id;
  final String title;
  final String body;
  final String category;
}

const builtInFaq = [
  Faq(
    'pair',
    'How do I connect with my partner?',
    'Open Settings and go to Your partner. Share your 6-character code. Your partner opens Ourly, goes to the same place, taps the button to enter your code and types it in. Everything either of you added before pairing is kept and merged into one shared space.',
    'Getting started',
  ),
  Faq(
    'solo',
    'Can I use Ourly on my own?',
    'Yes. You can note favourites, sizes, special days, gift ideas and memories about your partner without them joining. Invite them later and nothing is lost.',
    'Getting started',
  ),
  Faq(
    'private',
    'Who can see what we add?',
    'Only the two of you. Items marked Only me, such as gift ideas, stay visible to you alone. The Ourly team can see account details and counts for support, never the contents of your notes, photos or places.',
    'Privacy',
  ),
  Faq(
    'vault',
    'What is the vault?',
    'The vault is a locked part of Moments. Set a passcode in Settings, then mark any moment as locked. Locked moments stay hidden until the passcode is entered on that device.',
    'Privacy',
  ),
  Faq(
    'reminders',
    'I am not getting reminders',
    'Check that notifications are allowed for Ourly in your device settings. On Android 12 and later also allow Alarms and reminders. Reminders are scheduled on each device, so open the app once on every device you use.',
    'Reminders',
  ),
  Faq(
    'widgets',
    'How do I add a widget?',
    'On Android and iPhone, long-press the home screen, choose Widgets and pick Ourly. On Mac and Windows, use Settings, then Desktop widget, to keep a small card on top of your desktop.',
    'Widgets',
  ),
  Faq(
    'distance',
    'How does long distance mode work?',
    'Open Long distance from the Us tab or from Settings, then tap each city to set it. Ourly shows both local times, the weather where your partner is and the distance between you. Only the city is shared, never your live location.',
    'Long distance',
  ),
  Faq(
    'games',
    'How do games work when we are apart?',
    'Games are turn based. Make your move and your partner gets it on their device. On one phone, games switch to pass and play.',
    'Games',
  ),
  Faq(
    'reset',
    'I forgot my password',
    'On the sign-in screen choose Forgot password, enter your email and type the 6-digit code we send you, then choose a new password.',
    'Account',
  ),
  Faq(
    'delete',
    'How do I delete my account?',
    'Open Settings, then Account, then Delete account. This removes your account and sign-in. If your partner stays, the shared space stays with them.',
    'Account',
  ),
];

const milestoneDays = [100, 200, 300, 500, 750, 1000, 1500, 2000, 2500, 3000, 4000, 5000];

const quizDecoys = <String, List<String>>{
  'food': ['Mushroom risotto', 'Pad thai', 'Shakshuka', 'Ramen', 'Margherita pizza', 'Falafel wrap', 'Lasagne', 'Fish tacos'],
  'drinks': ['Matcha latte', 'Flat white', 'Mint lemonade', 'Chai', 'Hot chocolate', 'Sparkling water', 'Mango smoothie', 'Espresso'],
  'places': ['The old library', 'Harbour steps', 'Corner bakery', 'Botanical garden', 'Hilltop viewpoint', 'Night market', 'Riverside path', 'Tiny bookshop'],
  'colors': ['Teal', 'Burgundy', 'Mustard', 'Sky blue', 'Olive', 'Coral', 'Charcoal', 'Peach'],
  'style': ['Denim jacket', 'Linen shirt', 'Black dress', 'White trainers', 'Wool coat', 'Floral skirt', 'Oversized hoodie', 'Silk scarf'],
  'flowers': ['Peonies', 'Sunflowers', 'Lilies', 'Orchids', 'Daisies', 'Roses', 'Jasmine', 'Lavender'],
  'music': ['Lo-fi beats', 'Old jazz', 'Indie folk', 'Classic rock', 'Film scores', 'R and B', 'Acoustic covers', 'Synth pop'],
  'movies': ['A quiet drama', 'Animated classics', 'Heist films', 'Nature documentaries', 'Romantic comedies', 'Space epics', 'Crime series', 'Cooking shows'],
  'love': ['Words of affirmation', 'Acts of service', 'Receiving gifts', 'Quality time', 'Physical touch'],
  'little': ['Sings in the shower', 'Collects postcards', 'Talks to plants', 'Always early', 'Folds every receipt', 'Names the car'],
};

class Live {
  static List<String> questions = dailyQuestions;
  static List<DateIdea> ideas = dateIdeas;
  static Map<String, List<String>> decks = talkDecks;
  static List<SyncPair> pairs = syncPairs;
  static List<Faq> faq = builtInFaq;
}

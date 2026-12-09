export const KINDS = [
  ['profile', 'Profiles'],
  ['fact', 'Favourites and details'],
  ['day', 'Special days'],
  ['reminder', 'Reminders'],
  ['bucket', 'Bucket list'],
  ['moment', 'Moments'],
  ['place', 'Places'],
  ['note', 'Love notes'],
  ['mood', 'Moods'],
  ['ping', 'Love taps'],
  ['answer', 'Daily answers'],
  ['game', 'Games'],
  ['doodle', 'Doodles'],
];

export const KIND_LABEL = Object.fromEntries(KINDS);

export const PLATFORMS = [
  ['android', 'Android'],
  ['ios', 'iOS'],
  ['macos', 'Mac'],
  ['windows', 'Windows'],
  ['web', 'Web'],
];

export const PLATFORM_LABEL = Object.fromEntries(PLATFORMS);

export const PLATFORM_ICON = { android: 'phone', ios: 'phone', macos: 'monitor', windows: 'monitor', web: 'globe' };

export const TICKET_STATUS = [
  ['open', 'Open'],
  ['pending', 'Pending'],
  ['resolved', 'Resolved'],
  ['closed', 'Closed'],
];

export const TICKET_STATUS_LABEL = Object.fromEntries(TICKET_STATUS);

export const TICKET_STATUS_HINT = {
  open: 'Needs a reply from support',
  pending: 'Waiting on the person who asked',
  resolved: 'Marked as solved',
  closed: 'Closed for good',
};

export const TICKET_STATUS_TONE = { open: 'info', pending: 'warn', resolved: 'ok', closed: 'mute' };

export const PRIORITIES = [
  ['low', 'Low'],
  ['normal', 'Normal'],
  ['high', 'High'],
  ['urgent', 'Urgent'],
];

export const PRIORITY_LABEL = Object.fromEntries(PRIORITIES);

export const PRIORITY_TONE = { low: 'mute', normal: 'mute', high: 'warn', urgent: 'bad' };

export const CATEGORIES = ['Question', 'Problem', 'Account', 'Pairing', 'Idea'];

export const SOURCES = [
  ['app', 'App'],
  ['web', 'Web'],
];

export const CONTENT_TYPES = [
  ['question', 'Daily questions', 'Daily question'],
  ['date_idea', 'Date ideas', 'Date idea'],
  ['talk_card', 'Talk cards', 'Talk card'],
  ['sync', 'In sync', 'In sync pair'],
];

export const CONTENT_TYPE_LABEL = Object.fromEntries(CONTENT_TYPES.map(([key, many]) => [key, many]));
export const CONTENT_TYPE_ONE = Object.fromEntries(CONTENT_TYPES.map(([key, , one]) => [key, one]));

export const LEVELS = [
  ['info', 'Info'],
  ['success', 'Success'],
  ['warning', 'Warning'],
];

export const LEVEL_TONE = { info: 'info', success: 'ok', warning: 'warn' };
export const LEVEL_ICON = { info: 'info', success: 'check-circle', warning: 'alert' };

export const AUDIENCES = [
  ['all', 'Everyone'],
  ['paired', 'Paired'],
  ['solo', 'Solo'],
];

export const AUDIENCE_LABEL = Object.fromEntries(AUDIENCES);

export const FEATURES = [
  ['games', 'Games for two', 'Turn based games and pass and play'],
  ['map', 'Places map', 'The map of places a couple has saved'],
  ['vault', 'Vault', 'Passcode locked moments'],
  ['distance', 'Long distance', 'Local times, weather and distance'],
  ['doodles', 'Doodles', 'Drawing together'],
  ['capsules', 'Time capsules', 'Notes that open on a chosen day'],
];

export const ACTIONS = [
  ['user.status', 'Changed account status'],
  ['user.role', 'Changed role'],
  ['user.delete', 'Deleted account'],
  ['couple.delete', 'Deleted space'],
  ['devices.revoke', 'Signed out all devices'],
  ['announcement.create', 'Created announcement'],
  ['announcement.update', 'Edited announcement'],
  ['announcement.delete', 'Deleted announcement'],
  ['content.create', 'Added content'],
  ['content.bulk', 'Bulk added content'],
  ['content.update', 'Edited content'],
  ['content.delete', 'Deleted content'],
  ['help.create', 'Created help article'],
  ['help.update', 'Edited help article'],
  ['help.delete', 'Deleted help article'],
  ['config.update', 'Changed settings'],
];

export const ACTION_LABEL = Object.fromEntries(ACTIONS);

export const ACTION_TONE = {
  'user.status': 'warn',
  'user.role': 'info',
  'user.delete': 'bad',
  'couple.delete': 'bad',
  'devices.revoke': 'warn',
  'announcement.delete': 'bad',
  'content.delete': 'bad',
  'help.delete': 'bad',
  'config.update': 'info',
};

export const SAVED_REPLIES = [
  {
    title: 'Pairing steps',
    body: 'Hi {name},\n\nTo connect with your partner, open Settings, go to Your partner and share your 6-character code. Your partner opens Ourly, goes to the same place, taps the button to enter your code and types it in. Everything you both added before pairing is kept.\n\nTell us if the code is not accepted and we will take a closer look.',
  },
  {
    title: 'Reminders not arriving',
    body: 'Hi {name},\n\nPlease check that notifications are allowed for Ourly in your device settings. On Android 12 and later, also allow Alarms and reminders. Reminders are scheduled on each device, so open the app once on every device you use.\n\nDid that bring them back?',
  },
  {
    title: 'Password reset',
    body: 'Hi {name},\n\nOn the sign-in screen choose Forgot password, enter your email and type the 6-digit code we send you, then choose a new password. If the code does not arrive, check your spam folder and reply here.',
  },
  {
    title: 'Ask for details',
    body: 'Hi {name},\n\nThanks for telling us. So we can look into it, could you share which device you are using, the app version shown in Settings, then About, and what you did just before this happened?',
  },
  {
    title: 'Privacy reassurance',
    body: 'Hi {name},\n\nOnly the two of you can see what you add. Items marked Only me stay visible to you alone. Our team can see account details and counts for support, never the contents of your notes, photos or places.',
  },
  {
    title: 'Solved, anything else?',
    body: 'Hi {name},\n\nGlad that is sorted. We will mark this request as solved. Reply here any time if you need anything else.',
  },
];

export const PRIVACY_LINE = 'Counts only. What couples write, save and send is never shown here.';

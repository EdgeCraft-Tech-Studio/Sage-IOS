import 'package:flutter/painting.dart';
import 'package:sage/data/models/sage_models.dart';

const List<String> kApps = [
  'Instagram',
  'TikTok',
  'YouTube',
  'Snapchat',
  'X',
  'Reddit',
  'Facebook',
  'Discord',
  'Netflix',
  'Twitch',
  'WhatsApp',
  'Messages',
  'Mail',
  'Slack',
  'Safari',
  'Chrome',
  'Spotify',
  'Maps',
  'Notion',
  'LinkedIn',
  'Pinterest',
  'Amazon',
];

const List<(String, String, String)> kGuideSteps = [
  (
    '📲',
    'Snap on your puck',
    'Click SAGE onto the back of your phone. The gold “S” glows when it\'s connected.'
  ),
  (
    '🔔',
    'One firm buzz = your limit',
    'Cross your daily line and the puck buzzes once — your cue to pick it up.'
  ),
  (
    '🤍',
    'A gentle heartbeat = breathe',
    'Hold the puck and feel it pulse. Breathe with it for 15–30 seconds. That’s The Unlock.'
  ),
  (
    '🌿',
    'Then you choose',
    'Done for now, or a short grace. Grace shrinks each time — 5 min, then 2, then your top apps lock.'
  ),
  (
    '🔋',
    'Keep it charged',
    'A charge lasts days. If it ever disconnects, the app tells you right away.'
  ),
];

const List<String> kMentorLines = [
  'Nothing new is down there.',
  'The feed can wait.',
  'Boredom passes in about 90 seconds.',
  'You reached before you decided.',
  'Attention is the asset. Guard it.',
  'The pause is the power.',
  'Win the night, own the morning.',
  'Real rest has no autoplay.',
  'Enough is a full sentence.',
  'Your future self is watching.',
  'Quiet hands, quiet mind.',
  'The scroll never satisfies.',
  'One breath buys back the hour.',
  'Stillness is a skill. Train it.',
  'Closing it is a flex.',
  'Presence beats scrolling.',
  'The urge peaks, then dies.',
  'Look up. That’s the app.',
  'Ten minutes for ten years.',
  'You set the line.',
  'Cravings lie. Clocks don’t.',
  'The best posts are outside.',
  'Calm is an edge.',
  'Keep the streak breathing.',
];

const List<String> kCoach = [
  'Try one phone-free meal today — the easiest 30 minutes you’ll reclaim.',
  'Charge your phone outside the bedroom tonight.',
  '9–10 PM is your danger hour. Put something real there first.',
  'Turn on grayscale for an evening. Color is half the craving.',
  'Streak feeling shaky? Tell your Circle. Public streaks last twice as long.',
];

const Map<String, Color> kBrand = {
  'Instagram': Color(0xFFE1306C),
  'TikTok': Color(0xFF25F4EE),
  'YouTube': Color(0xFFFF0000),
  'Snapchat': Color(0xFFF7D000),
  'X': Color(0xFF1D9BF0),
  'Reddit': Color(0xFFFF4500),
  'Facebook': Color(0xFF1877F2),
  'Discord': Color(0xFF5865F2),
  'Netflix': Color(0xFFE50914),
  'Twitch': Color(0xFF9146FF),
  'WhatsApp': Color(0xFF25D366),
  'Spotify': Color(0xFF1DB954),
  'Safari': Color(0xFF1B88F4),
  'Chrome': Color(0xFF4285F4),
  'LinkedIn': Color(0xFF0A66C2),
  'Pinterest': Color(0xFFE60023),
  'Amazon': Color(0xFFFF9900),
  'Messages': Color(0xFF34C759),
  'Mail': Color(0xFF1B88F4),
  'Slack': Color(0xFF611F69),
  'Maps': Color(0xFF34A853),
  'Notion': Color(0xFFB8B8B8),
};

const List<(String, int)> kRanks = [
  ('Seedling', 0),
  ('Sprout', 100),
  ('Sapling', 250),
  ('Grove Keeper', 500),
  ('Elder', 1000),
  ('Sage', 2500)
];

const List<UsageCat> kCats = [
  UsageCat('Social', 'Social', Color(0xFFC56B52)),
  UsageCat('Entertainment', 'Entertainment', Color(0xFF6FA8D6)),
  UsageCat('Productivity', 'Work & Money', Color(0xFF5FBF8A)),
  UsageCat('Other', 'Other', Color(0xFFA89A7C)),
];

const List<String> kDayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const List<int> kHourW = [
  1,
  1,
  1,
  1,
  1,
  2,
  4,
  8,
  10,
  9,
  8,
  9,
  12,
  11,
  9,
  8,
  9,
  11,
  14,
  16,
  15,
  12,
  7,
  3
];

const List<(String, String)> kInsights = [
  (
    '🌙',
    'You scroll most between 10:00 and 11:30 PM — your quietest hours are your heaviest.'
  ),
  (
    '📅',
    "Thursdays are your heaviest day at ~3h 29m. Fridays aren't far behind."
  ),
  (
    '📈',
    'Instagram drives 38% of your week — tightening this one moves the needle most.'
  ),
];

/// (label, value, good, description) — shown in the weekly report.
const List<(String, String, bool, String)> kTrackers = [
  (
    'Longest focus',
    '2h 14m',
    true,
    'Your longest unbroken stretch away from the feed today. Athletes call it flow — you call it Tuesday.'
  ),
  (
    'Pickups',
    '38',
    false,
    'Times you woke the phone today. Fewer pickups, calmer mind. Down 12% from last week.'
  ),
  (
    'Wind-down',
    '82',
    true,
    'How gently you left the screen before sleep last night. Higher is better rest.'
  ),
  (
    'First hour',
    'Clean',
    true,
    'Whether your first waking hour stayed phone-free. Owning the morning owns the day.'
  ),
];

const List<AppUsage> kAppUsage = [
  AppUsage('Instagram', 'Social', 1.1, 7.4, 31.5,
      'Built to pull you back in. Tighten this one first — a 45-min cap is a strong start.'),
  AppUsage('TikTok', 'Social', 0.8, 5.6, 24.0,
      'The feed is endless on purpose. Give yourself one hard stop a day.'),
  AppUsage('YouTube', 'Entertainment', 0.6, 4.1, 18.2,
      'Great for learning, easy to binge. Keep it on purpose — kill autoplay.'),
  AppUsage('Snapchat', 'Social', 0.45, 3.0, 13.1,
      "Streaks aren't worth your evening. Check it, then close it."),
  AppUsage('X', 'Social', 0.35, 2.4, 10.6,
      'Doomscroll central. ~20 minutes keeps your head clear.'),
  AppUsage('Reddit', 'Social', 0.3, 2.1, 9.4,
      "Rabbit holes add up. Notice when you're just numbing out."),
  AppUsage('Netflix', 'Entertainment', 0.25, 2.6, 11.0,
      'Fine in a real break — not as all-day background noise.'),
  AppUsage('Safari', 'Other', 0.3, 2.0, 8.8,
      'A lot of this is mindless searching. Be intentional with it.'),
  AppUsage('Spotify', 'Entertainment', 0.5, 3.5, 15.0,
      "Music's healthy — this rarely needs cutting.",
      necessity: true),
  AppUsage('Messages', 'Social', 0.6, 4.2, 18.0,
      'Ideally under ~1h/day. Open it when someone texts you, not to pass time.',
      necessity: true),
  AppUsage('Mail', 'Productivity', 0.25, 1.7, 7.5,
      'Work tool. Batch it 2–3 times a day instead of all day long.',
      necessity: true),
  AppUsage('Phone', 'Other', 0.3, 2.0, 8.5,
      'Calls are real connection — never counted against you.',
      necessity: true),
  AppUsage('FaceTime', 'Other', 0.2, 1.4, 6.0,
      'Face-to-face time is a win. Not counted against you.',
      necessity: true),
  AppUsage(
      'Maps', 'Other', 0.15, 1.0, 4.5, 'A necessity — not counted against you.',
      necessity: true),
];

const List<CircleMember> kCircle = [
  CircleMember(
      'You',
      12,
      true,
      1.6,
      2,
      [1.4, 2.1, 1.1, 2.6, 1.8, 0.9, 1.6],
      '2h 14m',
      38,
      [
        ('Instagram', 0.7),
        ('YouTube', 0.4),
        ('Messages', 0.3),
        ('Safari', 0.2)
      ]),
  CircleMember(
      'Maya',
      8,
      true,
      1.2,
      1.5,
      [1.0, 1.4, 0.8, 1.6, 1.2, 1.1, 1.2],
      '3h 02m',
      24,
      [
        ('TikTok', 0.5),
        ('Snapchat', 0.3),
        ('Spotify', 0.2),
        ('Messages', 0.2)
      ]),
  CircleMember(
      'Sam',
      21,
      true,
      0.9,
      1.5,
      [0.8, 1.1, 0.6, 0.9, 1.0, 0.7, 0.9],
      '4h 10m',
      16,
      [('YouTube', 0.3), ('Reddit', 0.2), ('Notion', 0.2), ('Mail', 0.2)]),
  CircleMember(
      'Dad',
      3,
      false,
      3.4,
      2.5,
      [3.1, 3.8, 2.9, 4.2, 3.6, 3.0, 3.4],
      '0h 46m',
      71,
      [('Facebook', 1.2), ('YouTube', 0.9), ('Mail', 0.7), ('Safari', 0.6)]),
];

const List<BadgeItem> kBadges = [
  BadgeItem('First Leaf', '1 clean day', 1, 1),
  BadgeItem('Sprout', '3-day streak', 3, 3),
  BadgeItem('Sapling', '7-day streak', 7, 7),
  BadgeItem('Two Weeks', '14-day streak', 12, 14),
  BadgeItem('Grove', '30-day streak', 12, 30),
  BadgeItem('Deep Roots', '75 days — habit built', 12, 75),
  BadgeItem('Night Tamed', '7 clean nights', 7, 7),
  BadgeItem('Clean Sweep', '7 days under limit', 4, 7),
  BadgeItem('Recruiter', 'Bring 3 to your Circle', 1, 3),
];

/// This week's category minutes, Monday to Sunday.
const List<Map<String, int>> kBaseWeek = [
  {'Social': 70, 'Entertainment': 26, 'Productivity': 22, 'Other': 16},
  {'Social': 118, 'Entertainment': 40, 'Productivity': 14, 'Other': 20},
  {'Social': 52, 'Entertainment': 18, 'Productivity': 20, 'Other': 13},
  {'Social': 138, 'Entertainment': 44, 'Productivity': 10, 'Other': 17},
  {'Social': 86, 'Entertainment': 30, 'Productivity': 18, 'Other': 15},
  {'Social': 40, 'Entertainment': 16, 'Productivity': 12, 'Other': 11},
  {'Social': 72, 'Entertainment': 34, 'Productivity': 9, 'Other': 13},
];

const List<double> kWeekHours = [1.4, 2.1, 1.1, 2.6, 1.8, 0.9, 1.6];

const PillarRaw kPillarRaw = PillarRaw(
  longestFocusMin: 134,
  sessions: 5,
  brokenBy: 'Instagram',
  bestWindow: '9–11 AM',
  phoneDown: '11:02 PM',
  lastScroll: '11:00 PM',
  inBedMin: 22,
  firstPickup: '7:38 AM',
  lastScrollLate: true,
  pickups: 38,
  longestFreeMin: 185,
  screenFreeEves: 4,
  phoneFreeMeals: 2,
);

const List<(String, double)> kDistracting = [
  ('Instagram', 1.1),
  ('TikTok', 0.7),
  ('YouTube', 0.5),
  ('Reddit', 0.3)
];

// ── Offline mentor (used when signed out or the backend is unreachable) ──────
const List<(List<String>, String)> _replies = [
  (
    ['night', 'evening', 'bed', 'sleep', 'late'],
    'Nights are hardest — the day’s discipline is spent. Charge your phone outside the bedroom and leave a book where it used to sit. The first three nights are the wall; after that it goes quiet.'
  ),
  (
    ['bored', 'boredom'],
    'Boredom is your brain asking for something real. It peaks and passes in about 90 seconds. Next time, stand up and change rooms before you decide — motion beats the urge.'
  ),
  (
    ['instagram', 'tiktok', 'reel', 'scroll', 'feed', 'doom'],
    'The feed is built to never end, so “one more” has no bottom. Turn on greyscale and move the app off your home screen — dull and buried, you’ll reach for it far less.'
  ),
  (
    ['focus', 'work', 'study', 'concentrate'],
    'Focus is a muscle. Start with one 25-minute phone-in-another-room block a day and grow it. Your longest stretch already hit 2h 14m — that’s proof you can.'
  ),
  (
    ['relapse', 'failed', 'broke', 'streak', 'again', 'gave'],
    'A broken streak isn’t failure — it’s data. What happened right before? Name the trigger, not the guilt. Day 1 tomorrow, and I’ll be right here.'
  ),
  (
    ['why', 'addict', 'dopamine', 'hooked', 'can’t stop'],
    'It isn’t weak willpower — these apps are engineered by teams optimizing for your attention with variable rewards, the same trick as a slot machine. Knowing that is step one; designing your space so the easy choice is the good one is step two.'
  ),
];

String localMentorReply(String text) {
  final t = text.toLowerCase();
  for (final r in _replies) {
    if (r.$1.any(t.contains)) return r.$2;
  }
  return 'Tell me more — what’s the moment you keep losing? The time of day, the app, or the feeling right before you reach for it. We’ll build one small habit around it.';
}

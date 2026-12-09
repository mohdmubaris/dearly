class AppConfig {
  static const appName = 'Ourly';
  static const tagline = 'Everything about the one you love.';
  static const version = '1.0.0';

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const _key = String.fromEnvironment('SUPABASE_KEY');
  static const supabaseKey = _key == '' ? String.fromEnvironment('SUPABASE_ANON_KEY') : _key;
  static bool get cloud => supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;

  static const supportUrl = String.fromEnvironment('SUPPORT_URL');

  static const _social = String.fromEnvironment('SOCIAL_SIGN_IN');
  static const socialSignIn = _social == '' ? 'apple,google' : _social;
  static const googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  static const appGroupId = 'group.app.dearly.dearly';
  static const urlScheme = 'dearly';

  static const _tiles = String.fromEnvironment('MAP_TILES');
  static const tilesLight = _tiles == '' ? 'https://tile.openstreetmap.org/{z}/{x}/{y}.png' : _tiles;
  static const tilesDark = String.fromEnvironment('MAP_TILES_DARK');
  static const _credit = String.fromEnvironment('MAP_CREDIT');
  static const tileCredit = _credit == '' ? '© OpenStreetMap contributors' : _credit;

  static const citySearch = 'https://geocoding-api.open-meteo.com/v1/search';
  static const placeSearch = 'https://nominatim.openstreetmap.org/search';
  static const weather = 'https://api.open-meteo.com/v1/forecast';
}

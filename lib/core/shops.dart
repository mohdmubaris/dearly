import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class Shop {
  const Shop({required this.id, required this.name, required this.color, required this.icon, required this.web, this.search});

  final String id;
  final String name;
  final Color color;
  final IconData icon;
  final String web;
  final String? search;

  bool get canSearch => search != null;

  Color get ink => color.computeLuminance() > 0.3 ? const Color(0xFF1A1A1A) : Colors.white;
}

class ShopRegion {
  const ShopRegion({required this.id, required this.name, required this.countries, required this.shops});

  final String id;
  final String name;
  final List<String> countries;
  final List<Shop> shops;

  bool get isEverywhereElse => countries.isEmpty;
}

const searchPlaceholder = '{q}';

const shopRegions = <ShopRegion>[
  ShopRegion(
    id: 'gulf',
    name: 'Gulf',
    countries: ['AE', 'SA', 'KW', 'QA', 'BH', 'OM'],
    shops: [
      Shop(
        id: 'noon',
        name: 'Noon',
        color: Color(0xFFFEEE00),
        icon: Icons.shopping_bag_rounded,
        web: 'https://www.noon.com/uae-en/',
        search: 'https://www.noon.com/uae-en/search/?q={q}',
      ),
      Shop(
        id: 'amazon-ae',
        name: 'Amazon',
        color: Color(0xFFFF9900),
        icon: Icons.shopping_cart_rounded,
        web: 'https://www.amazon.ae/',
        search: 'https://www.amazon.ae/s?k={q}',
      ),
      Shop(id: 'talabat', name: 'Talabat', color: Color(0xFFFF5A00), icon: Icons.delivery_dining_rounded, web: 'https://www.talabat.com/uae'),
    ],
  ),
  ShopRegion(
    id: 'india',
    name: 'India',
    countries: ['IN'],
    shops: [
      Shop(id: 'zomato', name: 'Zomato', color: Color(0xFFE23744), icon: Icons.restaurant_rounded, web: 'https://www.zomato.com/'),
      Shop(
        id: 'swiggy',
        name: 'Swiggy',
        color: Color(0xFFFC8019),
        icon: Icons.delivery_dining_rounded,
        web: 'https://www.swiggy.com/',
        search: 'https://www.swiggy.com/search?query={q}',
      ),
      Shop(
        id: 'flipkart',
        name: 'Flipkart',
        color: Color(0xFF2874F0),
        icon: Icons.shopping_cart_rounded,
        web: 'https://www.flipkart.com/',
        search: 'https://www.flipkart.com/search?q={q}',
      ),
      Shop(
        id: 'blinkit',
        name: 'Blinkit',
        color: Color(0xFFF8CB46),
        icon: Icons.bolt_rounded,
        web: 'https://blinkit.com/',
        search: 'https://blinkit.com/s/?q={q}',
      ),
      Shop(
        id: 'amazon-in',
        name: 'Amazon India',
        color: Color(0xFFFF9900),
        icon: Icons.shopping_cart_rounded,
        web: 'https://www.amazon.in/',
        search: 'https://www.amazon.in/s?k={q}',
      ),
    ],
  ),
  ShopRegion(
    id: 'world',
    name: 'Everywhere else',
    countries: [],
    shops: [
      Shop(
        id: 'amazon',
        name: 'Amazon',
        color: Color(0xFFFF9900),
        icon: Icons.shopping_cart_rounded,
        web: 'https://www.amazon.com/',
        search: 'https://www.amazon.com/s?k={q}',
      ),
    ],
  ),
];

ShopRegion get everywhereElse => shopRegions.firstWhere((r) => r.isEverywhereElse, orElse: () => shopRegions.last);

ShopRegion regionFor(String? countryCode) {
  final code = countryCode?.trim().toUpperCase() ?? '';
  if (code.isEmpty) return everywhereElse;
  for (final region in shopRegions) {
    if (region.countries.contains(code)) return region;
  }
  return everywhereElse;
}

ShopRegion? regionById(String? id) {
  for (final region in shopRegions) {
    if (region.id == id) return region;
  }
  return null;
}

Shop? shopById(String? id) {
  if (id == null || id.isEmpty) return null;
  for (final region in shopRegions) {
    for (final shop in region.shops) {
      if (shop.id == id) return shop;
    }
  }
  return null;
}

String? deviceCountry() {
  final dispatcher = WidgetsBinding.instance.platformDispatcher;
  final main = dispatcher.locale.countryCode;
  if (main != null && main.isNotEmpty) return main;
  for (final locale in dispatcher.locales) {
    final code = locale.countryCode;
    if (code != null && code.isNotEmpty) return code;
  }
  return null;
}

Uri shopLink(Shop shop, String query) {
  final q = query.trim();
  final template = shop.search;
  if (template == null || q.isEmpty) return Uri.parse(shop.web);
  return Uri.parse(template.replaceAll(searchPlaceholder, Uri.encodeQueryComponent(q)));
}

Future<bool> openShop(Shop shop, [String query = '']) async {
  try {
    return await launchUrl(shopLink(shop, query), mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

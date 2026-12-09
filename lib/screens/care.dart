import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../core/shops.dart';
import '../data/care.dart';
import '../data/store.dart';
import '../ui/anim.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
import '../ui/style.dart';

Future<void> launchShop(BuildContext context, Shop shop, [String query = '']) async {
  final ok = await openShop(shop, query);
  if (!ok && context.mounted) toast(context, 'Could not open ${shop.name} right now.');
}

List<String> _wantLabels(Item item) {
  final ids = item.strings('wants');
  return [
    for (final w in careWants)
      if (ids.contains(w.id)) w.label,
  ];
}

class CareScreen extends StatefulWidget {
  const CareScreen({super.key});

  @override
  State<CareScreen> createState() => _CareScreenState();
}

class _CareScreenState extends State<CareScreen> {
  String? _feeling;
  final _wants = <String>{};
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _toggleWant(String id) {
    setState(() {
      if (!_wants.remove(id)) _wants.add(id);
    });
  }

  void _send(BuildContext button) {
    final store = context.read<Store>();
    final feeling = _feeling;
    if (feeling == null) {
      toast(context, 'Pick how you are feeling first.');
      return;
    }
    final wants = [
      for (final w in careWants)
        if (_wants.contains(w.id)) w.id,
    ];
    Haptic.success();
    Celebrate.hearts(button, origin: Celebrate.centerOf(button), count: 14);
    toast(context, '${store.partnerFirst} will see it on Today.');
    final item = store.askForCare(feeling: feeling, wants: wants, note: _note.text);
    FocusScope.of(context).unfocus();
    setState(() {
      _feeling = null;
      _wants.clear();
      _note.clear();
    });
    if (store.isDemo) _demoReply(store, item.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final name = store.partnerFirst;
    final solo = store.solo;
    final mine = store.myOpenCare;
    final waiting = !solo && mine != null && mine.s('status', CareStatus.open) == CareStatus.open ? mine : null;
    final past = store.pastCare();
    final theirs = store.partnerComfort;
    final ours = store.myComfort;
    return AppPage(
      title: 'Care and treats',
      intro: solo
          ? 'Keep your go-to treats in one place and open shops near you.'
          : 'Say how you feel and what would help. $name gets a card with shops nearby to order from.',
      children: [
        const CareCard(),
        const MyCareStatusCard(),
        if (waiting != null)
          FadeIn(
            key: ValueKey('waiting-${waiting.id}'),
            child: _Waiting(item: waiting),
          ),
        Section(
          title: 'How are you feeling?',
          top: waiting == null ? 4 : 26,
          child: FadeIn(index: 1, child: _askPanel(context, store)),
        ),
        if (!solo)
          Section(
            title: "$name's comfort list",
            subtitle: 'Their go-to orders',
            child: FadeIn(
              index: 2,
              child: theirs.isEmpty
                  ? Panel(
                      child: Row(
                        children: [
                          const IconSquare(Icons.favorite_border_rounded, size: 36),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '$name has not added any go-to orders yet. When they do, they show up here.',
                              style: context.tt.bodyMedium?.copyWith(color: context.c.muted),
                            ),
                          ),
                        ],
                      ),
                    )
                  : RowGroup(indent: 64, children: [for (final i in theirs) _ComfortRow(item: i, partner: true)]),
            ),
          ),
        Section(
          title: 'My comfort list',
          subtitle: solo ? 'Treats you love' : 'So $name knows exactly what to get',
          action: 'Add',
          onAction: () => editGoToOrder(context),
          child: FadeIn(
            index: 3,
            child: ours.isEmpty
                ? Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          solo
                              ? 'Add the treats you love, like a dish from a favourite place or a chocolate bar.'
                              : 'Add the treats you love, like a dish from a favourite place or a chocolate bar. $name will see this list.',
                          style: context.tt.bodyMedium,
                        ),
                        const SizedBox(height: 12),
                        SecondaryButton(
                          label: 'Add a go-to order',
                          icon: Icons.add_rounded,
                          expand: false,
                          height: 44,
                          onPressed: () => editGoToOrder(context),
                        ),
                      ],
                    ),
                  )
                : RowGroup(indent: 64, children: [for (final i in ours) _ComfortRow(item: i)]),
          ),
        ),
        Section(
          title: 'Shops near you',
          action: 'Change',
          onAction: () => pickShopRegion(context),
          child: const FadeIn(index: 4, child: _ShopsPanel()),
        ),
        if (past.isNotEmpty)
          Section(
            title: 'Past requests',
            child: FadeIn(
              index: 5,
              child: RowGroup(indent: 64, children: [for (final p in past) _PastRow(item: p)]),
            ),
          ),
      ],
    );
  }

  Widget _askPanel(BuildContext context, Store store) {
    final name = store.partnerFirst;
    final solo = store.solo;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in careFeelings)
                Pill(label: f.label, icon: f.icon, selected: _feeling == f.id, onTap: () => setState(() => _feeling = _feeling == f.id ? null : f.id)),
            ],
          ),
          const FieldLabel('What would help?', help: 'Pick as many as you like.'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final w in careWants) Pill(label: w.label, icon: w.icon, selected: _wants.contains(w.id), onTap: () => _toggleWant(w.id))],
          ),
          const SizedBox(height: 18),
          InputField(
            controller: _note,
            label: solo ? 'A note' : 'A note for $name',
            hint: 'Long day, cramps are bad',
            icon: Icons.notes_rounded,
            maxLines: 3,
            minLines: 1,
            enabled: !solo,
          ),
          const SizedBox(height: 18),
          Builder(
            builder: (button) => PrimaryButton(
              label: solo ? 'Let your partner know' : 'Let $name know',
              icon: Icons.favorite_rounded,
              onPressed: solo ? null : () => _send(button),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            solo
                ? 'Care requests go to your partner, so they need the two of you using Ourly together.'
                : '$name sees it on Today with shops to order from. Ourly never takes payments or places orders.',
            textAlign: TextAlign.center,
            style: context.tt.bodySmall,
          ),
        ],
      ),
    );
  }
}

void _demoReply(Store store, String id) {
  Future<void>.delayed(const Duration(seconds: 6), () {
    if (!store.isDemo) return;
    final item = store.find(id);
    if (item == null || item.s('status', CareStatus.open) != CareStatus.open) return;
    store.markOnTheWay(item, 'Something nice is on its way to you');
  });
}

class _Waiting extends StatelessWidget {
  const _Waiting({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final feeling = choiceOf(careFeelings, item.s('feeling'));
    final note = item.s('note');
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Pulse(child: IconSquare(feeling.icon, size: 44, solid: true)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Waiting for ${store.partnerFirst}', style: context.tt.titleMedium),
                    Text('You asked ${ago(item.createdAt)}', style: context.tt.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              TagLabel(feeling.label, icon: feeling.icon),
              for (final w in _wantLabels(item)) TagLabel(w),
            ],
          ),
          if (note.isNotEmpty) ...[const SizedBox(height: 10), Text('“$note”', style: context.tt.bodyMedium?.copyWith(color: c.muted))],
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: QuietButton(
              label: 'I am okay now',
              icon: Icons.check_rounded,
              onPressed: () {
                store.closeCare(item);
                toast(context, 'Closed. Glad you are feeling better.');
              },
            ),
          ),
        ],
      ),
    );
  }
}

class CareCard extends StatelessWidget {
  const CareCard({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final item = store.solo ? null : store.openCareFromPartner;
    return AnimatedSize(
      duration: Motion.medium,
      curve: Motion.curve,
      alignment: Alignment.topCenter,
      child: item == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FadeIn(
                key: ValueKey('care-${item.id}'),
                child: _CareCardBody(item: item),
              ),
            ),
    );
  }
}

class _CareCardBody extends StatelessWidget {
  const _CareCardBody({required this.item});

  final Item item;

  Future<void> _onTheWay(BuildContext button) async {
    final store = button.read<Store>();
    final name = store.partnerFirst;
    final line = await showSheet<String>(
      button,
      title: 'Treat on the way',
      subtitle: 'Add a line for $name if you like.',
      builder: (_) => _OnWayForm(name: name),
    );
    if (line == null || !button.mounted) return;
    Haptic.success();
    Celebrate.hearts(button, origin: Celebrate.centerOf(button), count: 16);
    toast(button, '$name will see that a treat is on the way.');
    store.markOnTheWay(item, line);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    const fg = Colors.white;
    final name = store.partnerFirst;
    final onWay = item.s('status') == CareStatus.onWay;
    final note = item.s('note');
    final line = item.s('onWayNote');
    final sentAt = item.t('onWayAt');
    final hasGoTo = store.partnerComfort.isNotEmpty;
    final label = context.tt.labelSmall?.copyWith(color: fg.withValues(alpha: 0.8), letterSpacing: 1.1);
    return Semantics(
      container: true,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c.accent, Color.lerp(c.accent, c.secondary, 0.4)!]),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: c.accent.withValues(alpha: 0.3), blurRadius: 28, offset: const Offset(0, 12), spreadRadius: -8)],
        ),
        child: Stack(
          children: [
            Positioned(right: -44, top: -54, child: _Blob(size: 160, color: fg.withValues(alpha: 0.12))),
            Positioned(left: -36, bottom: -70, child: _Blob(size: 140, color: fg.withValues(alpha: 0.08))),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _Heart(color: fg),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Care and treats · ${ago(item.createdAt)}', style: context.tt.labelMedium?.copyWith(color: fg.withValues(alpha: 0.82))),
                            const SizedBox(height: 4),
                            Text(
                              careLine(item, name),
                              style: context.tt.titleMedium?.copyWith(color: fg, fontSize: 18, height: 1.3, fontWeight: FontWeight.w700, letterSpacing: -0.2),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _Bubble(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.format_quote_rounded, size: 18, color: fg.withValues(alpha: 0.8)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(note, style: context.tt.bodyMedium?.copyWith(color: fg, height: 1.4)),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (onWay) ...[
                    const SizedBox(height: 12),
                    _Bubble(
                      child: Row(
                        children: [
                          const _Scooter(color: fg),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('You are sending a treat', style: context.tt.titleSmall?.copyWith(color: fg)),
                                const SizedBox(height: 2),
                                Text(
                                  line.isNotEmpty ? line : (sentAt == null ? '$name knows it is coming.' : 'Sent ${ago(sentAt)}'),
                                  style: context.tt.bodySmall?.copyWith(color: fg.withValues(alpha: 0.86)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text('ORDER FROM', style: label),
                  const SizedBox(height: 8),
                  ValueListenableBuilder<int>(
                    valueListenable: shopRegionVersion,
                    builder: (context, _, _) {
                      final query = careQuery(item);
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [for (final s in store.shopRegion.shops) ShopChip(shop: s, onColor: true, onTap: () => launchShop(context, s, query))],
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Opens the shop's own app or website. You order and pay there.",
                    style: context.tt.bodySmall?.copyWith(color: fg.withValues(alpha: 0.8)),
                  ),
                  const SizedBox(height: 14),
                  if (onWay)
                    _OnColorButton(
                      label: 'Mark as done',
                      icon: Icons.check_rounded,
                      outline: true,
                      onTap: () {
                        Haptic.success();
                        store.closeCare(item);
                        toast(context, 'Marked as done. That was kind of you.');
                      },
                    )
                  else
                    Builder(
                      builder: (button) => _OnColorButton(label: 'Treat on the way', icon: Icons.delivery_dining_rounded, onTap: () => _onTheWay(button)),
                    ),
                  if (hasGoTo)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Center(
                        child: QuietButton(
                          label: "See $name's go-to orders",
                          icon: Icons.favorite_border_rounded,
                          color: fg,
                          onPressed: () => showGoToOrders(context),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnWayForm extends StatefulWidget {
  const _OnWayForm({required this.name});

  final String name;

  @override
  State<_OnWayForm> createState() => _OnWayFormState();
}

class _OnWayFormState extends State<_OnWayForm> {
  final _line = TextEditingController();

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  void _send() => Navigator.of(context).pop(_line.text.trim());

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      InputField(
        controller: _line,
        label: 'A line for ${widget.name}',
        hint: 'Chocolate and a hug, about 30 minutes',
        icon: Icons.chat_bubble_outline_rounded,
        autofocus: true,
        action: TextInputAction.done,
        onSubmitted: (_) => _send(),
      ),
      const SizedBox(height: 18),
      PrimaryButton(label: 'Let ${widget.name} know', icon: Icons.delivery_dining_rounded, onPressed: _send),
      const SizedBox(height: 10),
      Text("Ourly does not place the order. Order in the shop's app, then tell ${widget.name} here.", textAlign: TextAlign.center, style: context.tt.bodySmall),
    ],
  );
}

class MyCareStatusCard extends StatelessWidget {
  const MyCareStatusCard({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final mine = store.solo ? null : store.myOpenCare;
    final item = mine != null && mine.s('status') == CareStatus.onWay ? mine : null;
    return AnimatedSize(
      duration: Motion.medium,
      curve: Motion.curve,
      alignment: Alignment.topCenter,
      child: item == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FadeIn(
                key: ValueKey('treat-${item.id}'),
                child: _StatusBody(item: item),
              ),
            ),
    );
  }
}

class _StatusBody extends StatelessWidget {
  const _StatusBody({required this.item});

  final Item item;

  void _thank(BuildContext button) {
    final store = button.read<Store>();
    Haptic.success();
    Celebrate.hearts(button, origin: Celebrate.centerOf(button), count: 18);
    toast(button, 'Sent ${store.partnerFirst} a heart.');
    store.closeCare(item);
    store.sendPing('heart');
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final name = store.partnerFirst;
    final line = item.s('onWayNote');
    final at = item.t('onWayAt');
    final wants = item.strings('wants').map(wantPhrase).toList();
    return Semantics(
      container: true,
      child: Panel(
        padding: EdgeInsets.zero,
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: c.wash, borderRadius: BorderRadius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const _GiftHop(size: 68),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('$name is sending you a treat', style: context.tt.titleMedium?.copyWith(fontSize: 17)),
                          const SizedBox(height: 3),
                          Text(
                            line.isNotEmpty ? '“$line”' : (at == null ? 'It is on its way.' : 'On its way since ${clock(at)}.'),
                            style: context.tt.bodyMedium?.copyWith(color: c.muted),
                          ),
                          if (wants.isNotEmpty) ...[const SizedBox(height: 2), Text('You asked for ${joinWords(wants)}.', style: context.tt.bodySmall)],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Builder(
                  builder: (button) => PrimaryButton(label: 'Thank you', icon: Icons.favorite_rounded, onPressed: () => _thank(button)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ShopBadge extends StatelessWidget {
  const ShopBadge({super.key, required this.shop, this.size = 30});

  final Shop shop;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: shop.color,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
    ),
    child: Icon(shop.icon, size: size * 0.54, color: shop.ink),
  );
}

class ShopChip extends StatelessWidget {
  const ShopChip({super.key, required this.shop, this.onTap, this.onColor = false});

  final Shop shop;
  final VoidCallback? onTap;
  final bool onColor;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fill = onColor ? Colors.white.withValues(alpha: 0.95) : (c.dark ? Colors.white.withValues(alpha: 0.06) : Colors.white.withValues(alpha: 0.7));
    final ink = onColor ? const Color(0xFF1F1A1D) : c.ink;
    return Semantics(
      button: true,
      label: 'Open ${shop.name}',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        radius: 99,
        child: Container(
          height: 40,
          padding: const EdgeInsets.fromLTRB(5, 5, 12, 5),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(99),
            border: onColor ? null : Border.all(color: c.line),
            boxShadow: onColor ? [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 4))] : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ShopBadge(shop: shop),
              const SizedBox(width: 8),
              Text(
                shop.name,
                style: context.tt.labelMedium?.copyWith(color: ink, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 4),
              Icon(Icons.arrow_outward_rounded, size: 15, color: ink.withValues(alpha: 0.55)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComfortRow extends StatelessWidget {
  const _ComfortRow({required this.item, this.partner = false});

  final Item item;
  final bool partner;

  @override
  Widget build(BuildContext context) {
    final shop = shopById(item.s('shop'));
    final text = item.text.isEmpty ? 'Something nice' : item.text;
    final Widget lead = shop == null ? const IconSquare(Icons.favorite_rounded, size: 36) : ShopBadge(shop: shop, size: 36);
    if (partner) {
      return RowItem(
        leading: lead,
        title: text,
        subtitle: shop?.name ?? 'Any shop',
        chevron: false,
        trailing: shop == null ? null : QuietButton(label: 'Open shop', onPressed: () => launchShop(context, shop, text)),
      );
    }
    return RowItem(
      leading: lead,
      title: text,
      subtitle: shop?.name ?? 'Any shop',
      onTap: () => editGoToOrder(context, item: item),
    );
  }
}

class _PastRow extends StatelessWidget {
  const _PastRow({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final mine = store.isMine(item);
    final feeling = choiceOf(careFeelings, item.s('feeling'));
    final wants = _wantLabels(item);
    final sent = item.t('onWayAt') != null;
    final outcome = sent ? (mine ? '${store.partnerFirst} sent a treat' : 'You sent a treat') : 'Closed';
    return RowItem(
      leading: IconSquare(feeling.icon, size: 36),
      title: '${mine ? 'You' : store.partnerFirst} · ${feeling.label}',
      subtitle: [if (wants.isNotEmpty) wants.join(', '), friendlyDay(item.createdAt), outcome].join(' · '),
    );
  }
}

class _ShopsPanel extends StatelessWidget {
  const _ShopsPanel();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    return ValueListenableBuilder<int>(
      valueListenable: shopRegionVersion,
      builder: (context, _, _) {
        final region = store.shopRegion;
        final picked = store.shopRegionPick != null;
        return Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(region.isEverywhereElse ? Icons.public_rounded : Icons.place_rounded, size: 18, color: c.accent),
                  const SizedBox(width: 6),
                  Expanded(child: Text(region.name, style: context.tt.titleSmall)),
                  Text(picked ? 'Picked by you' : 'From your phone', style: context.tt.bodySmall),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final s in region.shops) ShopChip(shop: s, onTap: () => launchShop(context, s))],
              ),
              const SizedBox(height: 12),
              Text("Ourly only opens the shop's own app or website. You order and pay there.", style: context.tt.bodySmall),
            ],
          ),
        );
      },
    );
  }
}

Future<void> pickShopRegion(BuildContext context) =>
    showSheet<void>(context, title: 'Shops near you', subtitle: 'Pick the shops you order from.', builder: (_) => const _RegionPicker());

class _RegionPicker extends StatelessWidget {
  const _RegionPicker();

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final c = context.c;
    final pick = store.shopRegionPick;
    final auto = regionFor(deviceCountry());
    void choose(String? id) {
      store.setShopRegion(id);
      Navigator.of(context).pop();
    }

    Widget? tick(bool on) => on ? Icon(Icons.check_circle_rounded, color: c.accent) : null;
    return RowGroup(
      children: [
        RowItem(
          icon: Icons.my_location_rounded,
          title: 'Automatic',
          subtitle: 'From your phone: ${auto.name}',
          trailing: tick(pick == null),
          chevron: false,
          onTap: () => choose(null),
        ),
        for (final r in shopRegions)
          RowItem(
            icon: r.isEverywhereElse ? Icons.public_rounded : Icons.storefront_rounded,
            title: r.name,
            subtitle: r.shops.map((s) => s.name).join(', '),
            trailing: tick(pick == r.id),
            chevron: false,
            onTap: () => choose(r.id),
          ),
      ],
    );
  }
}

Future<void> showGoToOrders(BuildContext context) {
  final store = context.read<Store>();
  return showSheet<void>(
    context,
    title: "${store.partnerFirst}'s go-to orders",
    subtitle: 'Open the shop to order. You pay in the shop.',
    builder: (_) => const _PartnerGoTo(),
  );
}

class _PartnerGoTo extends StatelessWidget {
  const _PartnerGoTo();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final list = store.partnerComfort;
    if (list.isEmpty) {
      return Text('${store.partnerFirst} has not added any go-to orders yet.', style: context.tt.bodyMedium?.copyWith(color: context.c.muted));
    }
    return RowGroup(indent: 64, children: [for (final i in list) _ComfortRow(item: i, partner: true)]);
  }
}

Future<void> editGoToOrder(BuildContext context, {Item? item}) {
  final store = context.read<Store>();
  return showSheet<void>(
    context,
    title: item == null ? 'Add a go-to order' : 'Edit go-to order',
    subtitle: store.solo ? 'Only you can see this.' : '${store.partnerFirst} can see this list.',
    builder: (_) => _ComfortForm(item: item),
  );
}

class _ComfortForm extends StatefulWidget {
  const _ComfortForm({this.item});

  final Item? item;

  @override
  State<_ComfortForm> createState() => _ComfortFormState();
}

class _ComfortFormState extends State<_ComfortForm> {
  late final _text = TextEditingController(text: widget.item?.text ?? '');
  late String _shop = widget.item?.s('shop') ?? '';

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final text = _text.text.trim();
    if (text.isEmpty) {
      toast(context, 'What do you love to get?');
      return;
    }
    final store = context.read<Store>();
    final item = widget.item;
    if (item == null) {
      store.addComfort(text, shop: _shop);
    } else {
      store.editComfort(item, text: text, shop: _shop);
    }
    Haptic.success();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final item = widget.item;
    final region = store.shopRegion;
    final current = shopById(_shop);
    final shops = [...region.shops, if (current != null && !region.shops.any((s) => s.id == current.id)) current];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        InputField(
          controller: _text,
          label: 'What do you love to get?',
          hint: 'The chicken soup from Leila',
          icon: Icons.favorite_border_rounded,
          autofocus: item == null,
        ),
        FieldLabel('Where from?', help: store.solo ? 'The shop to open.' : 'The shop ${store.partnerFirst} should open.'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Pill(label: 'Any shop', icon: Icons.storefront_rounded, selected: _shop.isEmpty, onTap: () => setState(() => _shop = '')),
            for (final s in shops) Pill(label: s.name, icon: s.icon, selected: _shop == s.id, onTap: () => setState(() => _shop = s.id)),
          ],
        ),
        FormActions(
          label: item == null ? 'Add to my list' : 'Save changes',
          onSave: _save,
          onDelete: item == null
              ? null
              : () {
                  store.remove(item);
                  Navigator.of(context).pop();
                  toast(context, 'Removed from your list', action: 'Undo', onAction: () => store.restore(item));
                },
        ),
      ],
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(16)),
    child: child,
  );
}

class _OnColorButton extends StatelessWidget {
  const _OnColorButton({required this.label, required this.icon, required this.onTap, this.outline = false});

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool outline;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fg = outline ? Colors.white : c.accent;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        radius: 99,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: outline ? Colors.white.withValues(alpha: 0.14) : Colors.white,
            borderRadius: BorderRadius.circular(99),
            border: outline ? Border.all(color: Colors.white.withValues(alpha: 0.5)) : null,
            boxShadow: outline ? null : [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 14, offset: const Offset(0, 6))],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: fg),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.labelLarge?.copyWith(color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Heart extends StatelessWidget {
  const _Heart({required this.color});

  final Color color;

  static const _size = 48.0;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: _size,
    child: Looping(
      duration: const Duration(milliseconds: 2400),
      builder: (context, t, child) => Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Transform.scale(
            scale: 1 + t * 0.5,
            child: Container(
              width: _size,
              height: _size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: color.withValues(alpha: (1 - t) * 0.45), width: 2),
              ),
            ),
          ),
          child!,
        ],
      ),
      child: Pulse(
        child: Container(
          width: _size,
          height: _size,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.2), shape: BoxShape.circle),
          child: Icon(Icons.favorite_rounded, color: color, size: _size * 0.5),
        ),
      ),
    ),
  );
}

class _Scooter extends StatelessWidget {
  const _Scooter({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Looping(
    duration: const Duration(milliseconds: 2600),
    builder: (context, t, child) => Transform.translate(offset: Offset(math.sin(t * 2 * math.pi) * 5, -math.sin(t * 4 * math.pi).abs() * 2), child: child),
    child: Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.2), shape: BoxShape.circle),
      child: Icon(Icons.delivery_dining_rounded, color: color, size: 24),
    ),
  );
}

class _GiftHop extends StatelessWidget {
  const _GiftHop({required this.size});

  final double size;

  static const _lanes = [-0.36, 0.34, 0.02];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox.square(
      dimension: size,
      child: Looping(
        duration: const Duration(milliseconds: 2400),
        builder: (context, t, child) {
          final hop = math.sin(t * 2 * math.pi).abs();
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < _lanes.length; i++)
                Builder(
                  builder: (_) {
                    final p = (t + i / _lanes.length) % 1.0;
                    final fade = p < 0.2 ? p / 0.2 : 1 - (p - 0.2) / 0.8;
                    final heart = 11.0 + i * 2;
                    return Positioned(
                      left: size / 2 + _lanes[i] * size + math.sin(p * 2 * math.pi) * 3 - heart / 2,
                      top: size * 0.45 - p * size * 0.8,
                      child: Opacity(
                        opacity: (fade * 0.9).clamp(0.0, 1.0),
                        child: Icon(Icons.favorite_rounded, size: heart, color: c.accent),
                      ),
                    );
                  },
                ),
              Transform.translate(
                offset: Offset(0, -hop * 5),
                child: Transform.rotate(angle: math.sin(t * 2 * math.pi) * 0.06, child: child),
              ),
            ],
          );
        },
        child: Orb(
          size: size * 0.78,
          child: Icon(Icons.redeem_rounded, color: Colors.white, size: size * 0.36),
        ),
      ),
    );
  }
}

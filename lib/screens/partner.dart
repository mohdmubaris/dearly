import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../ui/glass.dart';
import '../ui/motion.dart';
import '../ui/parts.dart';
import '../ui/theme.dart';

class PartnerTab extends StatefulWidget {
  const PartnerTab({super.key});

  @override
  State<PartnerTab> createState() => _PartnerTabState();
}

class _PartnerTabState extends State<PartnerTab> {
  final _search = TextEditingController();
  bool _aboutPartner = true;
  String? _category;

  @override
  void initState() {
    super.initState();
    final nav = context.read<Nav>();
    if (nav.focus != null) {
      _category = nav.focus;
      nav.focus = null;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
    final query = _search.text.trim().toLowerCase();
    final all = store.facts(aboutPartner: _aboutPartner);
    final shown = query.isEmpty
        ? all
        : all.where((f) => f.text.toLowerCase().contains(query) || f.s('note').toLowerCase().contains(query)).toList();
    final filled = [
      for (final c in factCategories)
        if ((_category == null || _category == c.id) && shown.any((f) => f.category == c.id)) c,
    ];
    final empty = [
      for (final c in factCategories)
        if (!all.any((f) => f.category == c.id)) c,
    ];
    final name = _aboutPartner ? store.partnerFirst : 'Me';

    return TabPage(
      header: TabHeader(
        leading: PersonAvatar(me: !_aboutPartner, size: 50),
        subtitle: 'Everything about',
        title: _aboutPartner ? store.partnerName : (store.myName.isEmpty ? 'Me' : store.myName),
      ),
      top: Segmented<bool>(
        options: [(true, store.partnerFirst), (false, 'Me')],
        value: _aboutPartner,
        onChanged: (v) => setState(() {
          _aboutPartner = v;
          _category = null;
        }),
      ),
      fab: AddFab(onTap: () => editFact(context, aboutPartner: _aboutPartner, category: _category)),
      children: [
        AppField(
          controller: _search,
          hint: 'Search ${all.length} ${all.length == 1 ? 'note' : 'notes'}',
          icon: Icons.search_rounded,
          onChanged: (_) => setState(() {}),
          action: TextInputAction.search,
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Pill(label: 'All', selected: _category == null, onTap: () => setState(() => _category = null)),
              for (final c in factCategories)
                if (all.any((f) => f.category == c.id))
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Pill(
                      label: c.label,
                      icon: c.icon,
                      selected: _category == c.id,
                      onTap: () => setState(() => _category = _category == c.id ? null : c.id),
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (all.isEmpty)
          EmptyState(
            icon: Icons.favorite_rounded,
            title: _aboutPartner ? 'Start with one thing $name loves' : 'Add what you love',
            action: 'Add',
            onAction: () => editFact(context, aboutPartner: _aboutPartner),
          )
        else if (filled.isEmpty)
          const EmptyState(icon: Icons.search_off_rounded, title: 'Nothing matches'),
        for (var i = 0; i < filled.length; i++)
          Entrance(
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _CategoryCard(
                category: filled[i],
                facts: shown.where((f) => f.category == filled[i].id).toList(),
                aboutPartner: _aboutPartner,
              ),
            ),
          ),
        if (empty.isNotEmpty && query.isEmpty && _category == null && all.isNotEmpty) ...[
          const SectionTitle('Add more'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in empty)
                Pill(
                  label: c.label,
                  icon: c.icon,
                  trailing: Icon(Icons.add_rounded, size: 16, color: d.faint),
                  onTap: () => editFact(context, aboutPartner: _aboutPartner, category: c.id),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category, required this.facts, required this.aboutPartner});

  final Choice category;
  final List<Item> facts;
  final bool aboutPartner;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return Glass(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBubble(category.icon, size: 38),
              const SizedBox(width: 12),
              Expanded(child: Text(category.label, style: context.tt.titleMedium)),
              IconBtn(
                icon: Icons.add_rounded,
                tooltip: 'Add to ${category.label}',
                size: 36,
                onTap: () => editFact(context, aboutPartner: aboutPartner, category: category.id),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in facts)
                Tap(
                  radius: 14,
                  onTap: () => editFact(context, aboutPartner: aboutPartner, item: f),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: d.field,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: d.line),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (f.data['color'] is int) ...[Swatch(f.i('color'), size: 16), const SizedBox(width: 8)],
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(f.text, style: context.tt.labelLarge?.copyWith(fontSize: 14)),
                              if (f.s('note').isNotEmpty)
                                Text(f.s('note'), style: context.tt.bodySmall?.copyWith(fontSize: 12)),
                            ],
                          ),
                        ),
                        if (f.isPrivate) ...[
                          const SizedBox(width: 7),
                          Icon(Icons.lock_rounded, size: 13, color: d.faint),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> editFact(BuildContext context, {required bool aboutPartner, Item? item, String? category}) => showSheet<void>(
  context,
  title: item == null ? 'New note' : 'Edit note',
  builder: (_) => _FactForm(aboutPartner: aboutPartner, item: item, category: category),
);

class _FactForm extends StatefulWidget {
  const _FactForm({required this.aboutPartner, this.item, this.category});

  final bool aboutPartner;
  final Item? item;
  final String? category;

  @override
  State<_FactForm> createState() => _FactFormState();
}

class _FactFormState extends State<_FactForm> {
  late final _text = TextEditingController(text: widget.item?.text ?? '');
  late final _note = TextEditingController(text: widget.item?.s('note') ?? '');
  late String _category = widget.item?.category ?? widget.category ?? factCategories.first.id;
  late int? _color = widget.item?.data['color'] is int ? widget.item!.i('color') : null;
  late bool _onlyMe = widget.item?.isPrivate ?? (_category == 'gifts' && widget.aboutPartner);

  @override
  void dispose() {
    _text.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    final store = context.read<Store>();
    final data = <String, dynamic>{
      'category': _category,
      'text': text,
      'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
      'color': swatchCategories.contains(_category) ? _color : null,
    };
    final item = widget.item;
    if (item == null) {
      store.add(
        Kind.fact,
        {...data, if (!widget.aboutPartner) 'aboutMe': true}..removeWhere((_, v) => v == null),
        onlyMe: _onlyMe,
      );
    } else {
      store.update(item, data, onlyMe: store.isMine(item) ? _onlyMe : null);
    }
    Haptic.success();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final choice = choiceOf(factCategories, _category);
    final item = widget.item;
    final store = context.read<Store>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ChoiceRow(
          choices: factCategories,
          value: _category,
          onChanged: (v) => setState(() {
            _category = v;
            if (item == null) _onlyMe = v == 'gifts' && widget.aboutPartner;
          }),
        ),
        const SizedBox(height: 18),
        AppField(
          controller: _text,
          hint: choice.hint,
          icon: choice.icon,
          autofocus: item == null,
          action: TextInputAction.done,
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 12),
        AppField(controller: _note, hint: 'Add a detail (optional)', icon: Icons.notes_rounded),
        if (swatchCategories.contains(_category)) ...[
          const FormLabel('Colour'),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final s in swatches)
                Tap(
                  radius: 99,
                  onTap: () => setState(() => _color = _color == s ? null : s),
                  child: Swatch(s, size: 34, selected: _color == s),
                ),
            ],
          ),
        ],
        if (item == null || store.isMine(item)) ...[
          const SizedBox(height: 16),
          SwitchTile(
            icon: Icons.lock_rounded,
            label: 'Only me',
            subtitle: 'Hidden from ${store.partnerFirst}',
            value: _onlyMe,
            onChanged: (v) => setState(() => _onlyMe = v),
          ),
        ],
        FormActions(
          onSave: _save,
          onDelete: item == null
              ? null
              : () {
                  store.remove(item);
                  Navigator.of(context).pop();
                  toast(context, 'Deleted', action: 'Undo', onAction: () => store.restore(item));
                },
        ),
      ],
    );
  }
}

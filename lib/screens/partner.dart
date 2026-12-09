import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../services/cloud.dart';
import '../ui/kit.dart';
import '../ui/style.dart';

class PartnerTab extends StatefulWidget {
  const PartnerTab({super.key});

  @override
  State<PartnerTab> createState() => _PartnerTabState();
}

class _PartnerTabState extends State<PartnerTab> {
  final _search = TextEditingController();
  bool _aboutPartner = true;

  @override
  void initState() {
    super.initState();
    final nav = context.read<Nav>();
    final focus = nav.focus;
    if (focus != null) {
      nav.focus = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openCategory(choiceOf(factCategories, focus));
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openCategory(Choice category) {
    final store = context.read<Store>();
    if (store.facts(aboutPartner: _aboutPartner, category: category.id).isEmpty) {
      editFact(context, aboutPartner: _aboutPartner, category: category.id);
    } else {
      open(context, _CategoryPage(category: category, aboutPartner: _aboutPartner));
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final both = context.feature('aboutMe');
    if (!both && !_aboutPartner) _aboutPartner = true;
    final name = store.partnerFirst;
    final raw = _search.text.trim();
    final query = raw.toLowerCase();
    final all = store.facts(aboutPartner: _aboutPartner);
    int countOf(String id) => all.where((f) => f.category == id).length;
    final filled = [
      for (final cat in factCategories)
        if (countOf(cat.id) > 0) cat,
    ];
    final empty = [
      for (final cat in factCategories)
        if (countOf(cat.id) == 0) cat,
    ];
    final searching = query.isNotEmpty && all.isNotEmpty;
    final matches = searching ? all.where((f) => f.text.toLowerCase().contains(query) || f.s('note').toLowerCase().contains(query)).toList() : const <Item>[];
    final hits = [
      for (final cat in factCategories)
        if (matches.any((f) => f.category == cat.id)) cat,
    ];

    final String summary;
    if (all.isEmpty) {
      summary = 'Nothing saved yet. Tap a group to start.';
    } else if (searching) {
      summary = '${matches.length} ${matches.length == 1 ? 'match' : 'matches'} for "$raw"';
    } else {
      summary = '${all.length} ${all.length == 1 ? 'note' : 'notes'} in ${filled.length} ${filled.length == 1 ? 'group' : 'groups'}';
    }

    Widget card(Choice cat) => _CategoryCard(category: cat, count: countOf(cat.id), onTap: () => _openCategory(cat));

    return TabScreen(
      maxWidth: context.wide ? 1080 : 720,
      leading: PersonAvatar(me: !_aboutPartner, size: 48),
      title: _aboutPartner ? name : 'About you',
      subtitle: _aboutPartner ? 'Everything you know about $name' : 'What you love, so $name can get it right',
      top: both ? Segments<bool>(items: [(true, name), (false, 'Me')], value: _aboutPartner, onChanged: (v) => setState(() => _aboutPartner = v)) : null,
      actions: [
        RoundButton(
          icon: Icons.add_rounded,
          tooltip: 'Add a note',
          filled: true,
          onTap: () => editFact(context, aboutPartner: _aboutPartner),
        ),
      ],
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(summary, style: context.tt.titleSmall),
              if (!store.solo) ...[const SizedBox(height: 2), _SharedLine(name: name, paired: store.paired)],
            ],
          ),
        ),
        if (all.isNotEmpty) ...[
          InputField(
            controller: _search,
            hint: 'Search your notes',
            icon: Icons.search_rounded,
            action: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            suffix: raw.isEmpty
                ? null
                : RoundButton(icon: Icons.close_rounded, tooltip: 'Clear search', plain: true, size: 44, onTap: () => setState(_search.clear)),
          ),
          const SizedBox(height: 18),
        ],
        if (searching) ...[
          if (matches.isEmpty)
            const EmptyState(icon: Icons.search_off_rounded, title: 'No notes match', message: 'Try a different word, or clear the search to see every group.'),
          for (var i = 0; i < hits.length; i++)
            Section(
              top: i == 0 ? 0 : 22,
              title: hits[i].label,
              child: _FactList(category: hits[i], facts: matches.where((f) => f.category == hits[i].id).toList(), aboutPartner: _aboutPartner),
            ),
        ] else ...[
          if (filled.isNotEmpty) _Grid(children: [for (final cat in filled) card(cat)]),
          if (empty.isNotEmpty)
            Section(
              top: filled.isEmpty ? 0 : 26,
              title: filled.isEmpty ? 'Pick a group to start' : 'Not added yet',
              subtitle: 'Tap one to add the first note',
              child: _Grid(children: [for (final cat in empty) card(cat)]),
            ),
        ],
      ],
    );
  }
}

class _SharedLine extends StatelessWidget {
  const _SharedLine({required this.name, required this.paired});

  final String name;
  final bool paired;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(Icons.people_outline_rounded, size: 15, color: context.c.muted),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          paired ? 'Shared with $name, except notes marked Only me.' : 'Shared with $name once they join, except notes marked Only me.',
          style: context.tt.bodySmall,
        ),
      ),
    ],
  );
}

class _Grid extends StatelessWidget {
  const _Grid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final cols = box.maxWidth >= 860 ? 4 : (box.maxWidth >= 560 ? 3 : 2);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i += cols)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = 0; j < cols; j++) ...[
                      if (j > 0) const SizedBox(width: 12),
                      Expanded(child: i + j < children.length ? children[i + j] : const SizedBox.shrink()),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category, required this.count, required this.onTap});

  final Choice category;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final filled = count > 0;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Panel(
          onTap: onTap,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconSquare(category.icon, size: 40, rainbow: filled, color: filled ? null : c.muted),
                  const Spacer(),
                  Icon(filled ? Icons.chevron_right_rounded : Icons.add_rounded, size: 20, color: c.faint),
                ],
              ),
              const SizedBox(height: 12),
              Text(category.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
              const SizedBox(height: 2),
              Text(
                filled ? '$count ${count == 1 ? 'note' : 'notes'}' : 'Add the first one',
                style: context.tt.bodySmall?.copyWith(color: filled ? c.muted : c.faint),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryPage extends StatelessWidget {
  const _CategoryPage({required this.category, required this.aboutPartner});

  final Choice category;
  final bool aboutPartner;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final facts = store.facts(aboutPartner: aboutPartner, category: category.id);
    final name = store.partnerFirst;
    final who = aboutPartner ? name : 'you';
    return AppPage(
      title: category.label,
      intro: category.hint.isEmpty ? 'About $who.' : 'About $who. For example: ${category.hint}',
      bottom: PrimaryButton(
        label: 'Add to ${category.label}',
        icon: Icons.add_rounded,
        onPressed: () => editFact(context, aboutPartner: aboutPartner, category: category.id),
      ),
      children: [
        if (facts.isEmpty)
          EmptyState(icon: category.icon, title: 'Nothing here yet', message: 'Use the button below to add the first one about $who.')
        else
          _FactList(category: category, facts: facts, aboutPartner: aboutPartner),
        if (!store.solo && facts.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 14, left: 2),
            child: _SharedLine(name: name, paired: store.paired),
          ),
      ],
    );
  }
}

class _FactList extends StatelessWidget {
  const _FactList({required this.category, required this.facts, required this.aboutPartner});

  final Choice category;
  final List<Item> facts;
  final bool aboutPartner;

  @override
  Widget build(BuildContext context) {
    final gutter = swatchCategories.contains(category.id) || facts.any((f) => f.data['color'] is int);
    return RowGroup(
      indent: gutter ? 64 : 14,
      children: [for (final f in facts) _FactRow(item: f, aboutPartner: aboutPartner, gutter: gutter)],
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.item, required this.aboutPartner, required this.gutter});

  final Item item;
  final bool aboutPartner;
  final bool gutter;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = context.read<Store>();
    final color = item.data['color'] is int ? item.i('color') : null;
    final note = item.s('note');
    return Semantics(
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () {
            Haptic.light();
            editFact(context, aboutPartner: aboutPartner, item: item);
          },
          highlightColor: c.ink.withValues(alpha: 0.04),
          splashFactory: NoSplash.splashFactory,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                children: [
                  if (gutter) ...[SizedBox(width: 36, child: color == null ? null : Center(child: Swatch(color, size: 24))), const SizedBox(width: 14)],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(item.text, style: context.tt.titleSmall),
                        if (note.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(note, style: context.tt.bodySmall),
                          ),
                        if (!store.isMine(item))
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text('Added by ${store.nameOf(item.author)}', style: context.tt.bodySmall?.copyWith(color: c.faint)),
                          ),
                        if (item.isPrivate)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.lock_outline_rounded, size: 13, color: c.muted),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text('Only you can see this', style: context.tt.labelSmall?.copyWith(color: c.muted)),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.chevron_right_rounded, size: 20, color: c.faint),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> editFact(BuildContext context, {required bool aboutPartner, Item? item, String? category}) {
  final name = context.read<Store>().partnerFirst;
  final who = aboutPartner ? name : 'you';
  return showSheet<void>(
    context,
    title: item == null ? 'Add a note about $who' : 'Edit note about $who',
    subtitle: 'Pick a topic, then write it down',
    builder: (_) => _FactForm(aboutPartner: aboutPartner, item: item, category: category),
  );
}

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
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Write something first');
      return;
    }
    final store = context.read<Store>();
    final data = <String, dynamic>{
      'category': _category,
      'text': text,
      'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
      'color': swatchCategories.contains(_category) ? _color : null,
    };
    final item = widget.item;
    if (item == null) {
      store.add(Kind.fact, {...data, if (!widget.aboutPartner) 'aboutMe': true}..removeWhere((_, v) => v == null), onlyMe: _onlyMe);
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
    final name = store.partnerFirst;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const FieldLabel('Topic'),
        ChoicePills(
          choices: factCategories,
          value: _category,
          onChanged: (v) => setState(() {
            _category = v;
            if (item == null) _onlyMe = v == 'gifts' && widget.aboutPartner;
          }),
        ),
        const SizedBox(height: 20),
        InputField(
          controller: _text,
          label: choice.label,
          hint: choice.hint.isEmpty ? 'Write it here' : 'For example: ${choice.hint}',
          autofocus: item == null,
          action: TextInputAction.done,
          error: _error,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 16),
        InputField(controller: _note, label: 'Extra detail', hint: 'Optional', help: 'Anything that helps, like where to find it'),
        if (swatchCategories.contains(_category)) ...[
          const FieldLabel('Colour', help: 'Pick the closest one. Tap it again to clear it.'),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (var i = 0; i < swatches.length; i++)
                Semantics(
                  button: true,
                  selected: _color == swatches[i],
                  label: 'Colour ${i + 1}',
                  excludeSemantics: true,
                  child: Pressable(
                    radius: 99,
                    onTap: () => setState(() => _color = _color == swatches[i] ? null : swatches[i]),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Swatch(swatches[i], size: 36, selected: _color == swatches[i]),
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (item == null || store.isMine(item)) ...[
          const SizedBox(height: 20),
          RowGroup(
            children: [
              ToggleRow(
                icon: Icons.lock_outline_rounded,
                title: 'Only me',
                subtitle: store.solo ? 'Keep it secret, for example gift ideas.' : 'Keep it secret, for example gift ideas. $name will not see it.',
                value: _onlyMe,
                onChanged: (v) => setState(() => _onlyMe = v),
              ),
            ],
          ),
        ],
        FormActions(
          label: item == null ? 'Save note' : 'Save changes',
          onSave: _save,
          onDelete: item == null
              ? null
              : () {
                  store.remove(item);
                  Navigator.of(context).pop();
                  toast(context, 'Note deleted', action: 'Undo', onAction: () => store.restore(item));
                },
        ),
      ],
    );
  }
}

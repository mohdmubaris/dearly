import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/config.dart';
import '../core/content.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../services/cloud.dart';
import '../ui/anim.dart';
import '../ui/kit.dart';
import '../ui/style.dart';

const _ticketCategories = [
  Choice('Question', 'Question', Icons.help_outline_rounded),
  Choice('Problem', 'Problem', Icons.bug_report_outlined),
  Choice('Account', 'Account', Icons.person_outline_rounded),
  Choice('Pairing', 'Pairing', Icons.link_rounded),
  Choice('Idea', 'Idea', Icons.lightbulb_outline_rounded),
];

String _statusLabel(String status) => switch (status) {
  'pending' => 'Answered',
  'resolved' => 'Solved',
  'closed' => 'Closed',
  _ => 'Open',
};

Color _statusColor(BuildContext context, String status) => switch (status) {
  'pending' => context.c.ok,
  'resolved' || 'closed' => context.c.muted,
  _ => context.c.accent,
};

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final _search = TextEditingController();
  String _query = '';
  String? _openFaq;
  Future<List<Ticket>>? _tickets;

  bool get _live {
    final cloud = context.read<Cloud>();
    return Cloud.on && cloud.signedIn && !context.read<Store>().isDemo;
  }

  @override
  void initState() {
    super.initState();
    if (_live) _tickets = context.read<Cloud>().tickets();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() => setState(() => _tickets = context.read<Cloud>().tickets());

  void _clearSearch() {
    _search.clear();
    setState(() => _query = '');
  }

  Future<void> _newTicket() async {
    final ticket = await showSheet<Ticket>(
      context,
      title: 'Send us a message',
      subtitle: 'Our reply shows up here in Help, under Your messages.',
      builder: (_) => const _TicketForm(),
    );
    if (ticket == null || !mounted) return;
    _reload();
    await open(context, _TicketPage(ticket: ticket));
    if (mounted) _reload();
  }

  Future<void> _openTicket(Ticket ticket) async {
    await open(context, _TicketPage(ticket: ticket));
    if (mounted) _reload();
  }

  void _copy(String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    toast(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final q = _query.trim().toLowerCase();
    final faq = Live.faq.where((f) => q.isEmpty || f.title.toLowerCase().contains(q) || f.body.toLowerCase().contains(q)).toList();
    final categories = <String>[];
    for (final f in faq) {
      if (!categories.contains(f.category)) categories.add(f.category);
    }
    final live = _live;
    final cloud = context.watch<Cloud>();

    final Widget contact;
    if (live) {
      contact = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrimaryButton(label: 'Send us a message', icon: Icons.chat_bubble_outline_rounded, onPressed: _newTicket),
          if (cloud.supportEmail.isNotEmpty) ...[
            const SizedBox(height: 12),
            RowGroup(
              children: [
                RowItem(
                  icon: Icons.alternate_email_rounded,
                  title: 'Email us',
                  subtitle: 'Tap to copy ${cloud.supportEmail}',
                  trailing: Icon(Icons.copy_rounded, size: 18, color: c.muted),
                  onTap: () => _copy(cloud.supportEmail, 'Email address copied'),
                ),
              ],
            ),
          ],
        ],
      );
    } else if (AppConfig.supportUrl.isNotEmpty) {
      contact = RowGroup(
        children: [
          RowItem(
            icon: Icons.language_rounded,
            title: 'Support website',
            subtitle: 'Tap to copy the link: ${AppConfig.supportUrl}',
            trailing: Icon(Icons.copy_rounded, size: 18, color: c.muted),
            onTap: () => _copy(AppConfig.supportUrl, 'Link copied'),
          ),
        ],
      );
    } else {
      contact = const RowGroup(
        children: [
          RowItem(icon: Icons.support_agent_rounded, title: 'Messages need a synced account', subtitle: 'Sign in with a synced account to message us'),
        ],
      );
    }

    return AppPage(
      title: 'Help',
      intro: 'Answers to common questions. Still stuck? Send us a message.',
      children: [
        InputField(
          controller: _search,
          hint: 'Search help',
          icon: Icons.search_rounded,
          action: TextInputAction.search,
          onChanged: (v) => setState(() => _query = v),
          suffix: _query.isEmpty ? null : RoundButton(icon: Icons.close_rounded, tooltip: 'Clear search', size: 40, plain: true, onTap: _clearSearch),
        ),
        if (faq.isEmpty)
          const EmptyState(icon: Icons.search_off_rounded, title: 'Nothing matches that', message: 'Try other words, or send us a message below.')
        else
          for (var i = 0; i < categories.length; i++)
            Section(
              title: categories[i],
              top: i == 0 ? 22 : 26,
              child: RowGroup(
                indent: 16,
                children: [
                  for (final f in faq.where((f) => f.category == categories[i]))
                    _FaqRow(faq: f, open: _openFaq == f.id, onTap: () => setState(() => _openFaq = _openFaq == f.id ? null : f.id)),
                ],
              ),
            ),
        Section(title: 'Contact us', subtitle: live && cloud.supportHours.isNotEmpty ? 'We reply ${cloud.supportHours}' : null, child: contact),
        if (live)
          Section(
            title: 'Your messages',
            subtitle: 'What you sent us, and our replies',
            child: FutureBuilder<List<Ticket>>(
              future: _tickets,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Skeleton(height: 64, radius: 20);
                }
                if (snap.hasError) {
                  return Callout(
                    icon: Icons.cloud_off_rounded,
                    title: 'Could not load your messages. Tap to try again',
                    body: Cloud.friendly(snap.error!),
                    color: c.warn,
                    onTap: _reload,
                  );
                }
                final tickets = snap.data ?? const <Ticket>[];
                if (tickets.isEmpty) {
                  return Panel(child: Text('Nothing here yet. Messages you send show up here with our replies.', style: context.tt.bodySmall));
                }
                return RowGroup(
                  children: [
                    for (final t in tickets)
                      RowItem(
                        leading: IconSquare(choiceOf(_ticketCategories, t.category).icon, size: 36, color: t.status == 'pending' ? c.ok : null),
                        title: t.subject.isEmpty ? 'No subject' : t.subject,
                        subtitle: 'Updated ${ago(t.updatedAt)}',
                        trailing: TagLabel(_statusLabel(t.status), color: _statusColor(context, t.status)),
                        chevron: true,
                        onTap: () => _openTicket(t),
                      ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

class _FaqRow extends StatelessWidget {
  const _FaqRow({required this.faq, required this.open, required this.onTap});

  final Faq faq;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      expanded: open,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () {
            Haptic.light();
            onTap();
          },
          highlightColor: c.ink.withValues(alpha: 0.04),
          splashFactory: NoSplash.splashFactory,
          child: AnimatedSize(
            duration: Motion.medium,
            curve: Motion.curve,
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(faq.title, style: context.tt.titleSmall)),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        duration: Motion.medium,
                        turns: open ? 0.5 : 0,
                        child: Icon(Icons.expand_more_rounded, color: c.muted),
                      ),
                    ],
                  ),
                  if (open)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, right: 8),
                      child: Text(faq.body, style: context.tt.bodyMedium?.copyWith(color: c.muted)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TicketForm extends StatefulWidget {
  const _TicketForm();

  @override
  State<_TicketForm> createState() => _TicketFormState();
}

class _TicketFormState extends State<_TicketForm> {
  final _subject = TextEditingController();
  final _body = TextEditingController();
  String _category = 'Question';
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_subject.text.trim().isEmpty || _body.text.trim().isEmpty) {
      toast(context, 'Add a subject and a message');
      return;
    }
    setState(() => _busy = true);
    try {
      final ticket = await context.read<Cloud>().createTicket(subject: _subject.text, category: _category, body: _body.text);
      if (mounted) Navigator.of(context).pop(ticket);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      toast(context, Cloud.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 8),
        child: Text('What is it about?', style: context.tt.labelLarge?.copyWith(fontSize: 14)),
      ),
      ChoicePills(choices: _ticketCategories, value: _category, onChanged: (c) => setState(() => _category = c)),
      const SizedBox(height: 18),
      InputField(controller: _subject, label: 'Subject', hint: 'A few words about it', autofocus: true, action: TextInputAction.next, maxLength: 120),
      const SizedBox(height: 14),
      InputField(controller: _body, label: 'Message', hint: 'Tell us what happened or what you need', maxLines: 8, minLines: 4, maxLength: 4000),
      FormActions(onSave: _send, label: 'Send message', loading: _busy),
    ],
  );
}

class _TicketPage extends StatefulWidget {
  const _TicketPage({required this.ticket});

  final Ticket ticket;

  @override
  State<_TicketPage> createState() => _TicketPageState();
}

class _TicketPageState extends State<_TicketPage> {
  final _reply = TextEditingController();
  final _scroll = ScrollController();
  List<TicketMessage>? _messages;
  String? _error;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reply.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final messages = await context.read<Cloud>().messages(widget.ticket.id);
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _error = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });
    } catch (e) {
      if (mounted) setState(() => _error = Cloud.friendly(e));
    }
  }

  Future<void> _send() async {
    final text = _reply.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await context.read<Cloud>().reply(widget.ticket.id, text);
      _reply.clear();
      await _load();
    } catch (e) {
      if (mounted) toast(context, Cloud.friendly(e));
    }
    if (mounted) setState(() => _sending = false);
  }

  Widget _bubble(BuildContext context, TicketMessage m, double maxWidth) {
    final c = context.c;
    final mine = !m.fromAdmin;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: mine ? c.accent : c.surface,
                  border: mine ? null : Border.all(color: c.line),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(mine ? 18 : 6),
                    bottomRight: Radius.circular(mine ? 6 : 18),
                  ),
                ),
                child: SelectableText(m.body, style: context.tt.bodyMedium?.copyWith(color: mine ? c.onAccent : c.ink)),
              ),
              const SizedBox(height: 4),
              Text('${mine ? 'You' : '${AppConfig.appName} team'}, ${ago(m.createdAt)}', style: context.tt.bodySmall?.copyWith(fontSize: 11.5)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final messages = _messages;
    final ticket = widget.ticket;
    final closed = ticket.status == 'closed';
    final maxWidth = math.min(MediaQuery.sizeOf(context).width, 680.0) * 0.78;

    final Widget body;
    if (messages == null) {
      body = Center(
        child: _error == null
            ? const Loader()
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center, style: context.tt.bodyMedium),
                    const SizedBox(height: 14),
                    SecondaryButton(label: 'Try again', icon: Icons.refresh_rounded, expand: false, onPressed: _load),
                  ],
                ),
              ),
      );
    } else {
      body = ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(pagePad, 4, pagePad, 16),
        itemCount: messages.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  TagLabel(_statusLabel(ticket.status), color: _statusColor(context, ticket.status)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(closed ? 'This request is closed' : 'Our replies show up here', style: context.tt.bodySmall)),
                ],
              ),
            );
          }
          return _bubble(context, messages[i - 1], maxWidth);
        },
      );
    }

    return AppPage(
      title: ticket.subject.isEmpty ? 'Your message' : ticket.subject,
      actions: [RoundButton(icon: Icons.refresh_rounded, tooltip: 'Check for new replies', onTap: _load)],
      bottom: closed
          ? Text(
              'This request is closed. Send a new message from Help if you need more.',
              textAlign: TextAlign.center,
              style: context.tt.bodySmall?.copyWith(color: c.muted),
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: InputField(controller: _reply, hint: 'Write a reply', maxLines: 5, minLines: 1, maxLength: 4000),
                ),
                const SizedBox(width: 10),
                RoundButton(icon: Icons.send_rounded, tooltip: 'Send reply', size: 50, filled: true, onTap: _sending ? null : _send),
              ],
            ),
      child: body,
    );
  }
}

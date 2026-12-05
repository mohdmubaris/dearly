import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/config.dart';
import '../core/content.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../services/cloud.dart';
import '../ui/glass.dart';
import '../ui/motion.dart';
import '../ui/parts.dart';
import '../ui/theme.dart';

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

  Future<void> _newTicket() async {
    final ticket = await showSheet<Ticket>(context, title: 'Ask for help', builder: (_) => const _TicketForm());
    if (ticket == null || !mounted) return;
    _reload();
    await open(context, _TicketPage(ticket: ticket));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final q = _query.trim().toLowerCase();
    final faq = Live.faq
        .where((f) => q.isEmpty || f.title.toLowerCase().contains(q) || f.body.toLowerCase().contains(q))
        .toList();
    final categories = <String>[];
    for (final f in faq) {
      if (!categories.contains(f.category)) categories.add(f.category);
    }
    final live = _live;
    final cloud = context.watch<Cloud>();

    return Screen(
      title: 'Help and support',
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 6, 16, 40 + MediaQuery.paddingOf(context).bottom),
        children: [
          AppField(
            controller: _search,
            hint: 'Search help',
            icon: Icons.search_rounded,
            action: TextInputAction.search,
            onChanged: (v) => setState(() => _query = v),
          ),
          if (faq.isEmpty)
            const EmptyState(icon: Icons.search_off_rounded, title: 'Nothing matches that')
          else
            for (final category in categories) ...[
              SectionTitle(category),
              for (final f in faq.where((f) => f.category == category))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Glass(
                    radius: 20,
                    shadow: false,
                    padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                    onTap: () => setState(() => _openFaq = _openFaq == f.id ? null : f.id),
                    child: AnimatedSize(
                      duration: Motion.medium,
                      curve: Motion.curve,
                      alignment: Alignment.topCenter,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(f.title, style: context.tt.titleSmall?.copyWith(fontSize: 15))),
                              AnimatedRotation(
                                duration: Motion.medium,
                                turns: _openFaq == f.id ? 0.5 : 0,
                                child: Icon(Icons.expand_more_rounded, color: d.muted),
                              ),
                            ],
                          ),
                          if (_openFaq == f.id) ...[
                            const SizedBox(height: 8),
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Text(f.body, style: context.tt.bodyMedium?.copyWith(color: d.muted)),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
            ],

          const SectionTitle('Contact us'),
          if (live) ...[
            PrimaryButton(label: 'Ask for help', icon: Icons.chat_bubble_rounded, onPressed: _newTicket),
            if (cloud.supportHours.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10, left: 4),
                child: Text('We reply ${cloud.supportHours}', style: context.tt.bodySmall),
              ),
            if (cloud.supportEmail.isNotEmpty) ...[
              const SizedBox(height: 10),
              Tile(
                leading: const IconBubble(Icons.alternate_email_rounded),
                title: 'Email us',
                subtitle: cloud.supportEmail,
                trailing: Icon(Icons.copy_rounded, size: 18, color: d.muted),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: cloud.supportEmail));
                  toast(context, 'Email address copied');
                },
              ),
            ],
            const SizedBox(height: 12),
            FutureBuilder<List<Ticket>>(
              future: _tickets,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Shimmer(height: 64, radius: 20),
                  );
                }
                if (snap.hasError) {
                  return Notice(
                    icon: Icons.cloud_off_rounded,
                    title: 'Could not load your requests',
                    body: Cloud.friendly(snap.error!),
                    color: d.warn,
                    onTap: _reload,
                  );
                }
                final tickets = snap.data ?? const <Ticket>[];
                return Column(
                  children: [
                    for (final t in tickets)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Tile(
                          leading: IconBubble(
                            choiceOf(_ticketCategories, t.category).icon,
                            color: t.status == 'pending' ? d.ok : null,
                          ),
                          title: t.subject,
                          subtitle: '${_statusLabel(t.status)} · ${ago(t.updatedAt)}',
                          trailing: Icon(Icons.chevron_right_rounded, color: d.faint),
                          onTap: () async {
                            await open(context, _TicketPage(ticket: t));
                            if (mounted) _reload();
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ] else if (AppConfig.supportUrl.isNotEmpty)
            Tile(
              leading: const IconBubble(Icons.language_rounded),
              title: 'Support portal',
              subtitle: AppConfig.supportUrl,
              trailing: Icon(Icons.copy_rounded, size: 18, color: d.muted),
              onTap: () {
                Clipboard.setData(const ClipboardData(text: AppConfig.supportUrl));
                toast(context, 'Link copied');
              },
            )
          else
            const Tile(
              leading: IconBubble(Icons.support_agent_rounded),
              title: 'Sign in with a synced account to message us',
            ),
        ],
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
      final ticket = await context.read<Cloud>().createTicket(
        subject: _subject.text,
        category: _category,
        body: _body.text,
      );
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
      ChoiceRow(choices: _ticketCategories, value: _category, onChanged: (c) => setState(() => _category = c)),
      const SizedBox(height: 14),
      AppField(controller: _subject, label: 'Subject', autofocus: true, action: TextInputAction.next, maxLength: 120),
      const SizedBox(height: 12),
      AppField(controller: _body, label: 'How can we help?', maxLines: 8, minLines: 4, maxLength: 4000),
      FormActions(onSave: _send, label: 'Send', loading: _busy),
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

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final messages = _messages;
    final closed = widget.ticket.status == 'closed';
    return Screen(
      title: widget.ticket.subject,
      actions: [IconBtn(icon: Icons.refresh_rounded, tooltip: 'Refresh', onTap: _load)],
      child: Column(
        children: [
          Expanded(
            child: messages == null
                ? Center(
                    child: _error == null
                        ? const HeartLoader()
                        : Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(_error!, textAlign: TextAlign.center, style: context.tt.bodyMedium),
                          ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    itemCount: messages.length,
                    itemBuilder: (context, i) {
                      final m = messages[i];
                      final mine = !m.fromAdmin;
                      return Align(
                        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Column(
                              crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    gradient: mine ? d.gradient : null,
                                    color: mine ? null : d.glassStrong,
                                    border: mine ? null : Border.all(color: d.line),
                                    borderRadius: BorderRadius.only(
                                      topLeft: const Radius.circular(20),
                                      topRight: const Radius.circular(20),
                                      bottomLeft: Radius.circular(mine ? 20 : 6),
                                      bottomRight: Radius.circular(mine ? 6 : 20),
                                    ),
                                  ),
                                  child: SelectableText(
                                    m.body,
                                    style: context.tt.bodyMedium?.copyWith(color: mine ? Colors.white : d.ink),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${mine ? 'You' : 'Dearly team'} · ${ago(m.createdAt)}',
                                  style: context.tt.bodySmall?.copyWith(fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (!closed)
            Padding(
              padding: EdgeInsets.fromLTRB(16, 6, 16, 14 + MediaQuery.paddingOf(context).bottom),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: AppField(
                      controller: _reply,
                      hint: 'Write a reply',
                      maxLines: 5,
                      minLines: 1,
                      maxLength: 4000,
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconBtn(
                    icon: Icons.send_rounded,
                    tooltip: 'Send',
                    size: 52,
                    filled: true,
                    onTap: _sending ? null : _send,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

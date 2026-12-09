import 'dart:async';
import 'dart:io' show File;
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../data/chat.dart';
import '../data/store.dart';
import '../services/media.dart';
import '../services/touch.dart';
import '../ui/anim.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import 'touch.dart';

Future<void> openChat(BuildContext context, {Offset? origin}) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 480),
      reverseTransitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (_, _, _) => const ChatScreen(),
      transitionsBuilder: (context, animation, secondary, child) {
        if (Motion.off(context)) return FadeTransition(opacity: animation, child: child);
        final size = MediaQuery.sizeOf(context);
        final from = origin ?? Offset(size.width - 50, size.height - 150);
        final far = [
          from,
          Offset(size.width - from.dx, from.dy),
          Offset(from.dx, size.height - from.dy),
          Offset(size.width - from.dx, size.height - from.dy),
        ].map((o) => o.distance).reduce(math.max);
        final curved = CurvedAnimation(parent: animation, curve: Motion.curve, reverseCurve: Curves.easeInCubic);
        final align = Alignment(from.dx / size.width * 2 - 1, from.dy / size.height * 2 - 1);
        return AnimatedBuilder(
          animation: curved,
          child: child,
          builder: (context, child) {
            final v = curved.value;
            return ClipPath(
              clipper: _Reveal(from, 29 + (far - 29) * v),
              child: Opacity(
                opacity: (v * 1.8).clamp(0.0, 1.0),
                child: Transform.scale(scale: 0.9 + 0.1 * v, alignment: align, child: child),
              ),
            );
          },
        );
      },
    ),
  );
}

class _Reveal extends CustomClipper<Path> {
  _Reveal(this.center, this.radius);

  final Offset center;
  final double radius;

  @override
  Path getClip(Size size) => Path()..addOval(Rect.fromCircle(center: center, radius: radius));

  @override
  bool shouldReclip(_Reveal old) => old.radius != radius || old.center != center;
}

class _Measure extends SingleChildRenderObjectWidget {
  const _Measure({required this.onSize, super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) => _MeasureBox(onSize);

  @override
  void updateRenderObject(BuildContext context, _MeasureBox renderObject) => renderObject.onSize = onSize;
}

class _MeasureBox extends RenderProxyBox {
  _MeasureBox(this.onSize);

  ValueChanged<Size> onSize;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    final s = size;
    if (s == _last) return;
    _last = s;
    WidgetsBinding.instance.addPostFrameCallback((_) => onSize(s));
  }
}

String _dayLabel(DateTime d) {
  final diff = daysBetween(DateTime.now(), d);
  if (diff == 0) return 'Today';
  if (diff == -1) return 'Yesterday';
  if (diff > -7 && diff < 0) return weekday(d);
  return d.year == DateTime.now().year ? shortDate(d) : longDate(d);
}

String _lastHere(DateTime d) {
  final diff = daysBetween(DateTime.now(), d);
  if (diff >= 0) return 'Online today';
  if (diff == -1) return 'Last here yesterday';
  if (diff > -7) return 'Last here on ${weekday(d)}';
  return 'Last here ${shortDate(d)}';
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

bool _bubbly(Item m) => m.type == 'text' || m.type == 'voice' || m.type.isEmpty;

Color _reactionColor(Palette c, String id) => switch (id) {
  'heart' => c.accent,
  'laugh' => const Color(0xFFF5A623),
  'wow' => const Color(0xFFFF8A3D),
  'sad' => const Color(0xFF4FA3F0),
  _ => const Color(0xFF3B82F6),
};

class _Entry {
  _Entry.day(this.day) : message = null, first = false, last = false, seen = false;

  _Entry.message(Item this.message, {required this.first, required this.last, required this.seen}) : day = null;

  final DateTime? day;
  final Item? message;
  final bool first;
  final bool last;
  final bool seen;

  String get key => message?.id ?? 'day-${isoDay(day!)}';
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late final Store _store;
  late final Set<String> _initial;
  Timer? _ticker;
  bool _typingShown = false;
  bool _hasText = false;
  bool _seenQueued = false;
  Item? _replyTo;
  double _topPad = 84;
  double _bottomPad = 150;

  AudioRecorder? _rec;
  AudioEncoder _encoder = AudioEncoder.aacLc;
  bool _recording = false;
  bool _starting = false;
  bool _released = false;
  bool _cancelled = false;
  double _downX = 0;
  double _dragX = 0;
  final Stopwatch _clock = Stopwatch();
  Timer? _recTimer;

  @override
  void initState() {
    super.initState();
    ChatPresence.enter();
    _store = context.read<Store>();
    _store.addListener(_onStore);
    _initial = _store.all(Kind.message).map((m) => m.id).toSet();
    _input.addListener(_onText);
    _typingShown = _store.partnerTyping;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final t = _store.partnerTyping;
      if (t != _typingShown) setState(() => _typingShown = t);
      if (_store.unreadCount > 0) _queueSeen();
    });
    _queueSeen();
  }

  @override
  void dispose() {
    ChatPresence.leave();
    _store.removeListener(_onStore);
    _ticker?.cancel();
    _recTimer?.cancel();
    final rec = _rec;
    if (rec != null) unawaited(rec.dispose());
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    final store = _store;
    scheduleMicrotask(store.stopTyping);
    super.dispose();
  }

  void _onStore() {
    if (!mounted) return;
    final t = _store.partnerTyping;
    if (t != _typingShown) _typingShown = t;
    if (_store.unreadCount > 0) _queueSeen();
  }

  void _queueSeen() {
    if (_seenQueued) return;
    _seenQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _seenQueued = false;
      if (!mounted) return;
      final state = WidgetsBinding.instance.lifecycleState;
      if (state != null && state != AppLifecycleState.resumed) return;
      if (ModalRoute.isCurrentOf(context) == false) return;
      _store.markSeen();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _onText() {
    final has = _input.text.trim().isNotEmpty;
    if (has != _hasText) setState(() => _hasText = has);
    if (has) _store.typing();
  }

  void _toBottom() {
    if (!_scroll.hasClients) return;
    if (Motion.off(context)) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(0, duration: Motion.slow, curve: Motion.curve);
    }
  }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    Haptic.light();
    _store.sendText(text, reply: _replyTo?.id);
    _input.clear();
    setState(() => _replyTo = null);
    WidgetsBinding.instance.addPostFrameCallback((_) => _toBottom());
  }

  void _sendText(String text) {
    _input.text = text;
    _send();
  }

  void _ping(String ping, BuildContext from) {
    Haptic.success();
    _store.sendChatPing(ping);
    Celebrate.hearts(context, origin: Celebrate.centerOf(from), count: 10, icon: ping == 'hug' ? Icons.volunteer_activism_rounded : Icons.favorite_rounded);
    WidgetsBinding.instance.addPostFrameCallback((_) => _toBottom());
  }

  void _reply(Item m) {
    Haptic.light();
    setState(() => _replyTo = m);
    _focus.requestFocus();
  }

  Future<AudioEncoder> _pickEncoder(AudioRecorder rec) async {
    for (final e in const [AudioEncoder.aacLc, AudioEncoder.opus, AudioEncoder.wav]) {
      try {
        if (await rec.isEncoderSupported(e)) return e;
      } catch (_) {}
    }
    return AudioEncoder.aacLc;
  }

  String _ext(AudioEncoder e) => switch (e) {
    AudioEncoder.opus => 'ogg',
    AudioEncoder.wav => 'wav',
    _ => 'm4a',
  };

  String? _mime(AudioEncoder e) => switch (e) {
    AudioEncoder.aacLc => 'audio/mp4',
    AudioEncoder.wav => 'audio/wav',
    AudioEncoder.opus => kIsWeb ? null : 'audio/ogg',
    _ => null,
  };

  Future<void> _recStart(Offset at) async {
    if (_recording || _starting) return;
    _starting = true;
    _released = false;
    _cancelled = false;
    _downX = at.dx;
    _dragX = 0;
    try {
      final rec = _rec ??= AudioRecorder();
      final allowed = await rec.hasPermission();
      if (!mounted) return;
      if (!allowed) {
        toast(context, 'The microphone is off for Ourly. You can still type.');
        return;
      }
      if (_released) {
        toast(context, 'Hold the mic to record a voice note.');
        return;
      }
      final encoder = await _pickEncoder(rec);
      final path = kIsWeb ? '' : '${(await getTemporaryDirectory()).path}/ourly_voice_${DateTime.now().millisecondsSinceEpoch}.${_ext(encoder)}';
      await rec.start(RecordConfig(encoder: encoder, numChannels: 1, bitRate: 64000, sampleRate: 44100), path: path);
      _encoder = encoder;
      if (!mounted) return;
      if (_released) {
        await rec.cancel();
        if (mounted) toast(context, 'Hold the mic to record a voice note.');
        return;
      }
      Haptic.success();
      _clock
        ..reset()
        ..start();
      setState(() => _recording = true);
      _recTimer?.cancel();
      _recTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (!mounted) return;
        setState(() {});
        if (_clock.elapsed >= const Duration(minutes: 2)) _recFinish();
      });
    } catch (_) {
      if (mounted) toast(context, 'Voice notes are not available here. You can still type.');
    } finally {
      _starting = false;
    }
  }

  void _recMove(Offset at) {
    if (!_recording) return;
    setState(() => _dragX = (at.dx - _downX).clamp(-170.0, 0.0));
    if (_dragX < -120) _recCancel();
  }

  Future<void> _recCancel() async {
    _released = true;
    if (!_recording) return;
    _cancelled = true;
    _recTimer?.cancel();
    _clock.stop();
    setState(() {
      _recording = false;
      _dragX = 0;
    });
    Haptic.heavy();
    try {
      await _rec?.cancel();
    } catch (_) {}
    if (mounted) toast(context, 'Voice note discarded.');
  }

  Future<void> _recFinish() async {
    _released = true;
    if (!_recording || _cancelled) return;
    final rec = _rec;
    if (rec == null) return;
    _recTimer?.cancel();
    _clock.stop();
    final seconds = _clock.elapsedMilliseconds / 1000;
    final media = context.read<Media>();
    final reply = _replyTo?.id;
    setState(() {
      _recording = false;
      _dragX = 0;
    });
    if (seconds < 0.8) {
      try {
        await rec.cancel();
      } catch (_) {}
      if (mounted) toast(context, 'Hold a little longer to record.');
      return;
    }
    try {
      final out = await rec.stop();
      if (out == null || out.isEmpty) throw StateError('empty');
      final Uint8List bytes;
      if (kIsWeb) {
        bytes = (await http.get(Uri.parse(out))).bodyBytes;
      } else {
        final file = File(out);
        bytes = await file.readAsBytes();
        unawaited(file.delete().then((_) {}, onError: (_) {}));
      }
      if (bytes.isEmpty) throw StateError('empty');
      if (bytes.lengthInBytes > Media.maxBytes) {
        if (mounted) toast(context, 'That voice note is too long to send.');
        return;
      }
      final id = media.save(bytes);
      _store.sendVoice(id, seconds.round().clamp(1, 600), mime: _mime(_encoder), reply: reply);
      Haptic.light();
      if (mounted) {
        setState(() => _replyTo = null);
        WidgetsBinding.instance.addPostFrameCallback((_) => _toBottom());
      }
    } catch (_) {
      if (mounted) toast(context, 'That voice note did not record. Try again.');
    }
  }

  List<_Entry> _entries(Store store, List<Item> msgs) {
    String? seenId;
    for (final m in msgs.reversed) {
      if (store.isMine(m) && m.b('seen')) {
        seenId = m.id;
        break;
      }
    }
    final out = <_Entry>[];
    bool joins(Item a, Item b) =>
        a.author == b.author && _sameDay(a.createdAt, b.createdAt) && b.createdAt.difference(a.createdAt).inMinutes.abs() < 5 && _bubbly(a) && _bubbly(b);
    for (var i = 0; i < msgs.length; i++) {
      final m = msgs[i];
      final prev = i > 0 ? msgs[i - 1] : null;
      final next = i < msgs.length - 1 ? msgs[i + 1] : null;
      if (prev == null || !_sameDay(prev.createdAt, m.createdAt)) out.add(_Entry.day(dayOf(m.createdAt)));
      out.add(_Entry.message(m, first: prev == null || !joins(prev, m), last: next == null || !joins(m, next), seen: m.id == seenId));
    }
    return out.reversed.toList();
  }

  void _actions(BuildContext bubble, Item m) {
    final box = bubble.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final store = _store;
    final mine = store.isMine(m);
    Haptic.success();
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: Colors.black.withValues(alpha: 0.24),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (dialog, animation, _) => _ActionLayer(
        anchor: rect,
        mine: mine,
        animation: animation,
        current: store.reactionOfMe(m),
        canCopy: m.type == 'text' && m.text.isNotEmpty,
        onReact: (r) {
          Navigator.of(dialog).pop();
          Haptic.light();
          store.react(m, r);
        },
        onReply: () {
          Navigator.of(dialog).pop();
          _reply(m);
        },
        onCopy: () {
          Navigator.of(dialog).pop();
          Clipboard.setData(ClipboardData(text: m.text));
          toast(context, 'Copied');
        },
        onDelete: mine
            ? () {
                Navigator.of(dialog).pop();
                store.remove(m);
                toast(context, 'Message removed', action: 'Undo', onAction: () => store.restore(m));
              }
            : null,
      ),
    );
  }

  Widget _composer(BuildContext context, Store store, double bottomGap) {
    final name = store.partnerFirst;
    final desktop =
        kIsWeb ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;
    final field = Focus(
      onKeyEvent: (node, event) {
        if (!desktop || event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey != LogicalKeyboardKey.enter && event.logicalKey != LogicalKeyboardKey.numpadEnter) {
          return KeyEventResult.ignored;
        }
        if (HardwareKeyboard.instance.isShiftPressed) return KeyEventResult.ignored;
        _send();
        return KeyEventResult.handled;
      },
      child: TextField(
        controller: _input,
        focusNode: _focus,
        minLines: 1,
        maxLines: 5,
        keyboardType: TextInputType.multiline,
        textCapitalization: TextCapitalization.sentences,
        style: context.tt.bodyLarge?.copyWith(fontSize: 15.5, height: 1.35),
        decoration: InputDecoration(
          hintText: 'Message $name',
          filled: false,
          isDense: true,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomGap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSwitcher(
            duration: Motion.medium,
            transitionBuilder: (child, a) => SizeTransition(
              sizeFactor: a,
              alignment: Alignment.bottomCenter,
              child: FadeTransition(opacity: a, child: child),
            ),
            child: _recording
                ? const SizedBox(width: double.infinity, key: ValueKey('none'))
                : Padding(
                    key: const ValueKey('quick'),
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Builder(
                          builder: (b) => _QuickAction(icon: Icons.favorite_rounded, label: 'Heart', onTap: () => _ping('heart', b)),
                        ),
                        const SizedBox(width: 8),
                        Builder(
                          builder: (b) => _QuickAction(icon: Icons.volunteer_activism_rounded, label: 'Hug', onTap: () => _ping('hug', b)),
                        ),
                        const SizedBox(width: 8),
                        _QuickAction(icon: Icons.touch_app_rounded, label: 'Touch', onTap: () => showTouchSheet(context)),
                      ],
                    ),
                  ),
          ),
          Frosted(
            strong: true,
            radius: BorderRadius.circular(28),
            padding: const EdgeInsets.all(5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AnimatedSize(
                  duration: Motion.medium,
                  curve: Motion.curve,
                  alignment: Alignment.bottomCenter,
                  child: _replyTo == null
                      ? const SizedBox(width: double.infinity)
                      : _ReplyPreview(item: _replyTo!, onClose: () => setState(() => _replyTo = null)),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: Motion.medium,
                        switchInCurve: Motion.curve,
                        transitionBuilder: (child, a) => FadeTransition(
                          opacity: a,
                          child: SlideTransition(
                            position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(a),
                            child: child,
                          ),
                        ),
                        child: _recording
                            ? _RecordingStrip(key: const ValueKey('rec'), elapsed: _clock.elapsed, drag: _dragX)
                            : KeyedSubtree(key: const ValueKey('field'), child: field),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _SendButton(
                      hasText: _hasText,
                      recording: _recording,
                      onSend: _send,
                      onHoldStart: _recStart,
                      onHoldMove: _recMove,
                      onHoldEnd: _recFinish,
                      onHoldCancel: _recCancel,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final msgs = store.messages;
    final entries = _entries(store, msgs);
    final typing = store.partnerTyping;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final bottomGap = keyboard > 0 ? 8.0 : MediaQuery.paddingOf(context).bottom + 10;
    final index = <String, int>{};
    final offset = typing ? 1 : 0;
    for (var i = 0; i < entries.length; i++) {
      index[entries[i].key] = i + offset;
    }
    if (typing) index['typing'] = 0;
    final width = MediaQuery.sizeOf(context).width;
    final maxBubble = math.min(width * 0.76, 520.0);

    final Widget list = msgs.isEmpty
        ? _EmptyChat(top: _topPad, bottom: _bottomPad, onPick: _sendText)
        : ListView.builder(
            controller: _scroll,
            reverse: true,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(12, _bottomPad + 6, 12, _topPad + 10),
            itemCount: entries.length + offset,
            findChildIndexCallback: (key) => key is ValueKey<String> ? index[key.value] : null,
            itemBuilder: (context, i) {
              if (typing && i == 0) {
                return const KeyedSubtree(key: ValueKey('typing'), child: _TypingBubble());
              }
              final e = entries[i - offset];
              final m = e.message;
              if (m == null) return _DaySeparator(key: ValueKey(e.key), label: _dayLabel(e.day!));
              return _MessageRow(
                key: ValueKey(e.key),
                item: m,
                mine: store.isMine(m),
                first: e.first,
                last: e.last,
                seen: e.seen,
                fresh: !_initial.contains(m.id),
                maxWidth: maxBubble,
                reply: m.s('reply').isEmpty ? null : store.find(m.s('reply')),
                onLongPress: (b) => _actions(b, m),
                onReply: () => _reply(m),
              );
            },
          );

    return Scaffold(
      backgroundColor: c.bg,
      resizeToAvoidBottomInset: true,
      body: Backdrop(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: Stack(
              children: [
                Positioned.fill(child: list),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: _Measure(
                    onSize: (s) {
                      if (mounted && (s.height - _topPad).abs() > 0.5) setState(() => _topPad = s.height);
                    },
                    child: _ChatHeader(typing: typing),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _Measure(
                    onSize: (s) {
                      if (mounted && (s.height - _bottomPad).abs() > 0.5) setState(() => _bottomPad = s.height);
                    },
                    child: _composer(context, store, bottomGap),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader({required this.typing});

  final bool typing;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final wide = context.wide;
    final top = MediaQuery.paddingOf(context).top;
    final last = store.lastMessage;
    final String status;
    if (last != null && store.isMine(last) && last.b('seen')) {
      status = 'Seen';
    } else {
      final active = store.partnerLastActive;
      status = active == null ? 'Just you two in here' : _lastHere(active);
    }
    final online = status == 'Online today' || status == 'Seen' || typing;
    return Padding(
      padding: wide ? EdgeInsets.fromLTRB(12, top + 12, 12, 0) : EdgeInsets.zero,
      child: Frosted(
        radius: wide ? BorderRadius.circular(26) : const BorderRadius.vertical(bottom: Radius.circular(26)),
        padding: EdgeInsets.fromLTRB(10, (wide ? 0 : top) + 8, 10, 10),
        child: Row(
          children: [
            RoundButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onTap: () => Navigator.of(context).maybePop()),
            const SizedBox(width: 12),
            Stack(
              clipBehavior: Clip.none,
              children: [
                const PersonAvatar(me: false, size: 42),
                Positioned(
                  right: -1,
                  bottom: -1,
                  child: AnimatedScale(
                    scale: online ? 1 : 0,
                    duration: Motion.medium,
                    curve: Curves.easeOutBack,
                    child: Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        color: c.ok,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.dark ? c.surface : Colors.white, width: 2.2),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(store.partnerName, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleMedium),
                  const SizedBox(height: 1),
                  SizedBox(
                    height: 18,
                    child: AnimatedSwitcher(
                      duration: Motion.medium,
                      layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(a),
                          child: child,
                        ),
                      ),
                      child: typing
                          ? Row(
                              key: const ValueKey('typing'),
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'typing',
                                  style: context.tt.bodySmall?.copyWith(color: c.accent, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(width: 5),
                                _Dots(color: c.accent, size: 4.5),
                              ],
                            )
                          : Text(status, key: ValueKey(status), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            RoundButton(icon: Icons.fingerprint_rounded, tooltip: 'Hold to touch', onTap: () => open(context, const TouchPadScreen())),
          ],
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.color, this.size = 6});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Looping(
    duration: const Duration(milliseconds: 1100),
    builder: (context, t, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Builder(
            builder: (context) {
              final phase = ((t - i * 0.16) % 1 + 1) % 1;
              final lift = phase < 0.4 ? math.sin(phase / 0.4 * math.pi) : 0.0;
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: size * 0.28),
                child: Transform.translate(
                  offset: Offset(0, -lift * size * 0.9),
                  child: Opacity(
                    opacity: 0.4 + 0.6 * lift,
                    child: Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    ),
  );
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const PersonAvatar(me: false, size: 26),
          const SizedBox(width: 8),
          _Arrive(
            mine: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: c.edge),
                boxShadow: c.lift,
              ),
              child: _Dots(color: c.muted, size: 7),
            ),
          ),
        ],
      ),
    );
  }
}

class _DaySeparator extends StatelessWidget {
  const _DaySeparator({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: c.dark ? Colors.white.withValues(alpha: 0.07) : Colors.white.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: c.edge),
          ),
          child: Text(label, style: context.tt.labelSmall?.copyWith(color: c.muted, letterSpacing: 0.4)),
        ),
      ),
    );
  }
}

class _Arrive extends StatefulWidget {
  const _Arrive({required this.child, required this.mine, this.enabled = true});

  final Widget child;
  final bool mine;
  final bool enabled;

  @override
  State<_Arrive> createState() => _ArriveState();
}

class _ArriveState extends State<_Arrive> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 460));

  @override
  void initState() {
    super.initState();
    if (widget.enabled && !Motion.reduce) {
      _c.forward();
    } else {
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(parent: _c, curve: Curves.easeOutBack);
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final v = curve.value;
        return Opacity(
          opacity: _c.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset((widget.mine ? 18 : -18) * (1 - v), 22 * (1 - v)),
            child: Transform.scale(scale: 0.86 + 0.14 * v, alignment: widget.mine ? Alignment.bottomRight : Alignment.bottomLeft, child: child),
          ),
        );
      },
    );
  }
}

class _SwipeReply extends StatefulWidget {
  const _SwipeReply({required this.child, required this.onReply});

  final Widget child;
  final VoidCallback onReply;

  @override
  State<_SwipeReply> createState() => _SwipeReplyState();
}

class _SwipeReplyState extends State<_SwipeReply> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, lowerBound: 0, upperBound: 84);
  bool _armed = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: (d) {
        _c.value = (_c.value + d.delta.dx * 0.8).clamp(0.0, 84.0);
        final armed = _c.value > 58;
        if (armed && !_armed) Haptic.light();
        _armed = armed;
      },
      onHorizontalDragEnd: (_) {
        if (_armed) widget.onReply();
        _armed = false;
        _c.animateTo(0, duration: const Duration(milliseconds: 260), curve: Curves.easeOutBack);
      },
      onHorizontalDragCancel: () {
        _armed = false;
        _c.animateTo(0, duration: const Duration(milliseconds: 200));
      },
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final p = (_c.value / 58).clamp(0.0, 1.0);
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              if (_c.value > 2)
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: Opacity(
                      opacity: p,
                      child: Transform.scale(
                        scale: 0.6 + 0.4 * p,
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(color: p >= 1 ? c.accent : c.tint, shape: BoxShape.circle),
                          child: Icon(Icons.reply_rounded, size: 18, color: p >= 1 ? Colors.white : c.accent),
                        ),
                      ),
                    ),
                  ),
                ),
              Transform.translate(offset: Offset(_c.value, 0), child: child),
            ],
          );
        },
      ),
    );
  }
}

BorderRadius _corners(bool mine, bool first, bool last) {
  const big = Radius.circular(20);
  const small = Radius.circular(6);
  return mine
      ? BorderRadius.only(topLeft: big, bottomLeft: big, topRight: first ? big : small, bottomRight: last ? big : small)
      : BorderRadius.only(topRight: big, bottomRight: big, topLeft: first ? big : small, bottomLeft: last ? big : small);
}

BoxDecoration _bubbleDecoration(Palette c, bool mine, BorderRadius radius) => mine
    ? BoxDecoration(
        gradient: c.gradient,
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: c.accent.withValues(alpha: c.dark ? 0.22 : 0.2),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      )
    : BoxDecoration(
        color: c.surface,
        borderRadius: radius,
        border: Border.all(color: c.edge),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: c.dark ? 0.2 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      );

class _MessageRow extends StatelessWidget {
  const _MessageRow({
    super.key,
    required this.item,
    required this.mine,
    required this.first,
    required this.last,
    required this.seen,
    required this.fresh,
    required this.maxWidth,
    required this.onLongPress,
    required this.onReply,
    this.reply,
  });

  final Item item;
  final bool mine;
  final bool first;
  final bool last;
  final bool seen;
  final bool fresh;
  final double maxWidth;
  final Item? reply;
  final void Function(BuildContext bubble) onLongPress;
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final reactions = item.map('reactions').values.whereType<String>().toList();
    final radius = _corners(mine, first, last);
    final Widget bubble = switch (item.type) {
      'voice' => _VoiceBubble(item: item, mine: mine, radius: radius, maxWidth: maxWidth, reply: reply),
      'ping' => _PingBubble(item: item, fresh: fresh),
      'touch' => _TouchBubble(item: item, mine: mine, radius: radius),
      _ => _TextBubble(item: item, mine: mine, radius: radius, reply: reply),
    };
    final Widget body = Builder(
      builder: (b) => GestureDetector(
        onLongPress: () => onLongPress(b),
        onSecondaryTap: () => onLongPress(b),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: reactions.isEmpty ? 0 : 14),
              child: bubble,
            ),
            if (reactions.isNotEmpty)
              Positioned(
                bottom: 0,
                left: mine ? 10 : null,
                right: mine ? null : 10,
                child: _ReactionChip(reactions: reactions),
              ),
          ],
        ),
      ),
    );
    final time = clock(item.createdAt);
    final footer = last || seen;
    final column = Column(
      crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: _SwipeReply(onReply: onReply, child: body),
        ),
        if (footer)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 6, right: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  time,
                  style: context.tt.labelSmall?.copyWith(color: c.faint, fontWeight: FontWeight.w600),
                ),
                if (seen) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.done_all_rounded, size: 14, color: c.accent),
                  const SizedBox(width: 3),
                  Text('Seen', style: context.tt.labelSmall?.copyWith(color: c.accent)),
                ],
              ],
            ),
          ),
      ],
    );
    return Padding(
      padding: EdgeInsets.only(top: first ? 10 : 3),
      child: _Arrive(
        enabled: fresh,
        mine: mine,
        child: Row(
          mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!mine) ...[
              SizedBox(
                width: 26,
                child: last
                    ? Padding(
                        padding: EdgeInsets.only(bottom: footer ? 22 : 0),
                        child: const PersonAvatar(me: false, size: 26),
                      )
                    : null,
              ),
              const SizedBox(width: 8),
            ],
            Flexible(child: column),
          ],
        ),
      ),
    );
  }
}

class _ReactionChip extends StatelessWidget {
  const _ReactionChip({required this.reactions});

  final List<String> reactions;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final kinds = <String>[];
    for (final r in reactions) {
      if (!kinds.contains(r)) kinds.add(r);
    }
    return TweenAnimationBuilder<double>(
      key: ValueKey(reactions.join(',')),
      tween: Tween(begin: Motion.reduce ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 620),
      curve: Curves.elasticOut,
      builder: (context, v, child) => Transform.scale(scale: v, child: child),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: c.dark ? c.surface : Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: c.edge, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: c.dark ? 0.3 : 0.08),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final k in kinds)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: Icon(reactionOf(k).icon, size: 15, color: _reactionColor(c, k)),
              ),
            if (reactions.length > 1) ...[const SizedBox(width: 3), Text('${reactions.length}', style: context.tt.labelSmall?.copyWith(color: c.muted))],
          ],
        ),
      ),
    );
  }
}

class _Quote extends StatelessWidget {
  const _Quote({required this.item, required this.onGradient});

  final Item item;
  final bool onGradient;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = context.read<Store>();
    final ink = onGradient ? Colors.white : c.ink;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
      decoration: BoxDecoration(
        color: onGradient ? Colors.white.withValues(alpha: 0.18) : c.sunken,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: onGradient ? Colors.white : c.accent, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(store.isMine(item) ? 'You' : store.partnerFirst, style: context.tt.labelSmall?.copyWith(color: onGradient ? Colors.white : c.accent)),
          Text(
            messagePreview(store, item),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.tt.bodySmall?.copyWith(color: ink.withValues(alpha: 0.82)),
          ),
        ],
      ),
    );
  }
}

class _TextBubble extends StatelessWidget {
  const _TextBubble({required this.item, required this.mine, required this.radius, this.reply});

  final Item item;
  final bool mine;
  final BorderRadius radius;
  final Item? reply;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: _bubbleDecoration(c, mine, radius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (reply != null) _Quote(item: reply!, onGradient: mine),
          Text(item.text, style: context.tt.bodyMedium?.copyWith(color: mine ? Colors.white : c.ink, fontSize: 15, height: 1.38)),
        ],
      ),
    );
  }
}

class _PingBubble extends StatelessWidget {
  const _PingBubble({required this.item, required this.fresh});

  final Item item;
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final hug = item.s('ping') == 'hug';
    final icon = ShaderMask(
      shaderCallback: (r) => c.gradient.createShader(r),
      blendMode: BlendMode.srcIn,
      child: Icon(hug ? Icons.volunteer_activism_rounded : Icons.favorite_rounded, size: 54, color: Colors.white),
    );
    return Semantics(
      label: hug ? 'Hug' : 'Heart',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: fresh ? Pulse(child: icon) : icon,
      ),
    );
  }
}

class _TouchBubble extends StatefulWidget {
  const _TouchBubble({required this.item, required this.mine, required this.radius});

  final Item item;
  final bool mine;
  final BorderRadius radius;

  @override
  State<_TouchBubble> createState() => _TouchBubbleState();
}

class _TouchBubbleState extends State<_TouchBubble> {
  int _plays = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final pattern = touchPattern(widget.item.s('pattern'));
    final ink = widget.mine ? Colors.white : c.ink;
    return Semantics(
      button: true,
      label: '${pattern.label}, tap to feel it',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () {
          setState(() => _plays++);
          playTouch(pattern.id);
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
          decoration: _bubbleDecoration(c, widget.mine, widget.radius),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TouchGlyph(pattern: pattern, trigger: _plays, size: 38, inverse: widget.mine),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(pattern.label, style: context.tt.titleSmall?.copyWith(color: ink)),
                    Text('Tap to feel it', style: context.tt.bodySmall?.copyWith(color: ink.withValues(alpha: 0.72))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VoiceBubble extends StatefulWidget {
  const _VoiceBubble({required this.item, required this.mine, required this.radius, required this.maxWidth, this.reply});

  final Item item;
  final bool mine;
  final BorderRadius radius;
  final double maxWidth;
  final Item? reply;

  @override
  State<_VoiceBubble> createState() => _VoiceBubbleState();
}

class _VoiceBubbleState extends State<_VoiceBubble> {
  static _VoiceBubbleState? _active;

  AudioPlayer? _player;
  final List<StreamSubscription<dynamic>> _subs = [];
  Duration _at = Duration.zero;
  Duration? _total;
  bool _playing = false;
  bool _loading = false;

  @override
  void dispose() {
    if (_active == this) _active = null;
    for (final s in _subs) {
      s.cancel();
    }
    final p = _player;
    if (p != null) unawaited(p.dispose());
    super.dispose();
  }

  AudioPlayer _create() {
    final p = AudioPlayer();
    _subs
      ..add(
        p.onPlayerStateChanged.listen((s) {
          if (mounted) setState(() => _playing = s == PlayerState.playing);
        }),
      )
      ..add(
        p.onPositionChanged.listen((d) {
          if (mounted) setState(() => _at = d);
        }),
      )
      ..add(
        p.onDurationChanged.listen((d) {
          if (mounted && d > Duration.zero) setState(() => _total = d);
        }),
      )
      ..add(
        p.onPlayerComplete.listen((_) {
          if (mounted) {
            setState(() {
              _playing = false;
              _at = Duration.zero;
            });
          }
        }),
      );
    return p;
  }

  Future<void> _pause() async {
    try {
      await _player?.pause();
    } catch (_) {}
  }

  Future<void> _toggle() async {
    if (_loading) return;
    final media = context.read<Media>();
    if (_playing) {
      await _pause();
      return;
    }
    final other = _active;
    if (other != null && other != this) await other._pause();
    _active = this;
    final p = _player ??= _create();
    if (p.state == PlayerState.paused && _at > Duration.zero) {
      await p.resume();
      return;
    }
    setState(() => _loading = true);
    final bytes = await media.load(widget.item.s('audio'));
    if (!mounted) return;
    if (bytes == null) {
      setState(() => _loading = false);
      toast(context, 'This voice note is still on its way.');
      return;
    }
    try {
      final mime = widget.item.s('mime');
      await p.play(BytesSource(bytes, mimeType: mime.isEmpty ? null : mime));
    } catch (_) {
      if (mounted) toast(context, 'This voice note cannot play on this device.');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _seek(double fraction) async {
    final total = _total;
    final p = _player;
    if (total == null || p == null) return;
    try {
      await p.seek(total * fraction.clamp(0.0, 1.0));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final mine = widget.mine;
    final seconds = widget.item.i('seconds');
    final total = _total ?? Duration(seconds: seconds);
    final progress = total.inMilliseconds == 0 ? 0.0 : (_at.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    final ink = mine ? Colors.white : c.ink;
    final strong = mine ? Colors.white : c.accent;
    final label = _playing || _at > Duration.zero ? voiceLength(_at.inSeconds) : voiceLength(seconds);
    final seed = widget.item.id.hashCode;
    final wave = (widget.maxWidth - 122).clamp(70.0, 150.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
      decoration: _bubbleDecoration(c, mine, widget.radius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.reply != null)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: _Quote(item: widget.reply!, onGradient: mine),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                button: true,
                label: _playing ? 'Pause voice note' : 'Play voice note',
                excludeSemantics: true,
                child: Pressable(
                  onTap: _toggle,
                  radius: 99,
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: mine ? Colors.white.withValues(alpha: 0.22) : null,
                      gradient: mine ? null : c.gradient,
                    ),
                    child: _loading
                        ? const Padding(
                            padding: EdgeInsets.all(10),
                            child: Loader(color: Colors.white, size: 4),
                          )
                        : AnimatedSwitcher(
                            duration: Motion.fast,
                            transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                            child: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(_playing), color: Colors.white, size: 24),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTapDown: (d) => _seek(d.localPosition.dx / wave),
                child: SizedBox(
                  width: wave,
                  height: 30,
                  child: CustomPaint(
                    painter: _Wave(
                      seed: seed,
                      progress: progress,
                      played: strong,
                      rest: ink.withValues(alpha: mine ? 0.42 : 0.2),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                label,
                style: context.tt.labelMedium?.copyWith(color: ink.withValues(alpha: 0.85), fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Wave extends CustomPainter {
  _Wave({required this.seed, required this.progress, required this.played, required this.rest});

  final int seed;
  final double progress;
  final Color played;
  final Color rest;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(seed);
    const bars = 26;
    final gap = size.width / bars;
    final w = math.max(2.0, gap * 0.52);
    for (var i = 0; i < bars; i++) {
      final shape = 0.35 + 0.65 * math.sin((i / (bars - 1)) * math.pi);
      final h = size.height * (0.18 + 0.82 * shape * (0.45 + 0.55 * rnd.nextDouble()));
      final x = i * gap + (gap - w) / 2;
      final done = (i + 0.5) / bars <= progress;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, (size.height - h) / 2, w, h), Radius.circular(w)), Paint()..color = done ? played : rest);
    }
  }

  @override
  bool shouldRepaint(_Wave old) => old.progress != progress || old.played != played || old.rest != rest || old.seed != seed;
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        radius: 99,
        child: Frosted(
          radius: BorderRadius.circular(99),
          padding: const EdgeInsets.fromLTRB(11, 8, 14, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ShaderMask(
                shaderCallback: (r) => c.gradient.createShader(r),
                blendMode: BlendMode.srcIn,
                child: Icon(icon, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 6),
              Text(label, style: context.tt.labelMedium?.copyWith(color: c.ink)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReplyPreview extends StatelessWidget {
  const _ReplyPreview({required this.item, required this.onClose});

  final Item item;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = context.read<Store>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 2, 4),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        decoration: BoxDecoration(
          color: c.tint,
          borderRadius: BorderRadius.circular(18),
          border: Border(left: BorderSide(color: c.accent, width: 3)),
        ),
        child: Row(
          children: [
            Icon(Icons.reply_rounded, size: 18, color: c.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Replying to ${store.isMine(item) ? 'yourself' : store.partnerFirst}', style: context.tt.labelSmall?.copyWith(color: c.accent)),
                  Text(messagePreview(store, item), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
                ],
              ),
            ),
            RoundButton(icon: Icons.close_rounded, tooltip: 'Cancel reply', size: 32, plain: true, onTap: onClose),
          ],
        ),
      ),
    );
  }
}

class _RecordingStrip extends StatelessWidget {
  const _RecordingStrip({super.key, required this.elapsed, required this.drag});

  final Duration elapsed;
  final double drag;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fade = (1 + drag / 120).clamp(0.0, 1.0);
    return SizedBox(
      height: 46,
      child: Row(
        children: [
          const SizedBox(width: 12),
          Looping(
            duration: const Duration(milliseconds: 1000),
            builder: (context, t, _) => Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: c.bad.withValues(alpha: 0.55 + 0.45 * math.sin(t * math.pi)),
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: c.bad.withValues(alpha: 0.4), blurRadius: 8)],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(voiceLength(elapsed.inSeconds), style: context.tt.titleSmall?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
          Expanded(
            child: Transform.translate(
              offset: Offset(drag * 0.5, 0),
              child: Opacity(
                opacity: fade,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Looping(
                      duration: const Duration(milliseconds: 1300),
                      builder: (context, t, child) => Transform.translate(offset: Offset(-6 * math.sin(t * math.pi), 0), child: child),
                      child: Icon(Icons.chevron_left_rounded, size: 20, color: c.muted),
                    ),
                    Flexible(
                      child: Text(
                        'Slide to cancel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.tt.bodySmall?.copyWith(color: c.muted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.hasText,
    required this.recording,
    required this.onSend,
    required this.onHoldStart,
    required this.onHoldMove,
    required this.onHoldEnd,
    required this.onHoldCancel,
  });

  final bool hasText;
  final bool recording;
  final VoidCallback onSend;
  final ValueChanged<Offset> onHoldStart;
  final ValueChanged<Offset> onHoldMove;
  final VoidCallback onHoldEnd;
  final VoidCallback onHoldCancel;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final face = AnimatedScale(
      scale: recording ? 1.22 : 1,
      duration: Motion.medium,
      curve: Curves.easeOutBack,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (recording)
            Looping(
              duration: const Duration(milliseconds: 1200),
              builder: (context, t, _) => Container(
                width: 46 + 26 * t,
                height: 46 + 26 * t,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.accent.withValues(alpha: 0.25 * (1 - t)),
                ),
              ),
            ),
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: c.gradient,
              boxShadow: [BoxShadow(color: c.accent.withValues(alpha: 0.32), blurRadius: 14, offset: const Offset(0, 5))],
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutBack,
              transitionBuilder: (child, a) => RotationTransition(
                turns: Tween(begin: 0.6, end: 1.0).animate(a),
                child: ScaleTransition(scale: a, child: child),
              ),
              child: Icon(hasText ? Icons.arrow_upward_rounded : Icons.mic_rounded, key: ValueKey(hasText), color: Colors.white, size: 24),
            ),
          ),
        ],
      ),
    );
    if (hasText) {
      return Semantics(
        button: true,
        label: 'Send',
        excludeSemantics: true,
        child: Pressable(onTap: onSend, radius: 99, child: face),
      );
    }
    return Semantics(
      button: true,
      label: 'Hold to record a voice note',
      excludeSemantics: true,
      child: Tooltip(
        message: 'Hold to record',
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => onHoldStart(e.position),
          onPointerMove: (e) => onHoldMove(e.position),
          onPointerUp: (_) => onHoldEnd(),
          onPointerCancel: (_) => onHoldCancel(),
          child: face,
        ),
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.top, required this.bottom, required this.onPick});

  final double top;
  final double bottom;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final name = store.partnerFirst;
    return Padding(
      padding: EdgeInsets.fromLTRB(pagePad, top + 12, pagePad, bottom + 12),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Looping(
                duration: const Duration(milliseconds: 3200),
                builder: (context, t, child) => Transform.translate(offset: Offset(0, -6 * math.sin(t * 2 * math.pi)), child: child),
                child: const Orb(size: 92, child: Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 38)),
              ),
              const SizedBox(height: 22),
              FadeIn(
                child: Text(
                  'Say hello to $name',
                  textAlign: TextAlign.center,
                  style: Fonts.display(size: 38, color: context.c.ink),
                ),
              ),
              const SizedBox(height: 6),
              FadeIn(
                index: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: Text(
                    'Messages, voice notes and little touches, just between you two.',
                    textAlign: TextAlign.center,
                    style: context.tt.bodyMedium?.copyWith(color: context.c.muted),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              FadeIn(
                index: 2,
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final line in const ['Thinking of you', 'Good morning, you', 'Miss you already']) Pill(label: line, onTap: () => onPick(line)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionLayer extends StatelessWidget {
  const _ActionLayer({
    required this.anchor,
    required this.mine,
    required this.animation,
    required this.current,
    required this.canCopy,
    required this.onReact,
    required this.onReply,
    required this.onCopy,
    this.onDelete,
  });

  final Rect anchor;
  final bool mine;
  final Animation<double> animation;
  final String? current;
  final bool canCopy;
  final ValueChanged<String> onReact;
  final VoidCallback onReply;
  final VoidCallback onCopy;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    const barHeight = 56.0;
    const barWidth = 5 * 46.0 + 14;
    const menuWidth = 210.0;
    final menuHeight = 52.0 * (1 + (canCopy ? 1 : 0) + (onDelete != null ? 1 : 0)) + 12;
    final barAbove = anchor.top - barHeight - 10 > pad.top + 8;
    final barTop = barAbove ? anchor.top - barHeight - 10 : anchor.bottom + 10;
    final menuBelow = (barAbove ? anchor.bottom : barTop + barHeight) + 10 + menuHeight < size.height - pad.bottom - 8;
    final menuTop = menuBelow
        ? (barAbove ? anchor.bottom : barTop + barHeight) + 10
        : math.max(pad.top + 8, (barAbove ? barTop : anchor.top) - menuHeight - 10);
    double side(double width) {
      final left = mine ? anchor.right - width : anchor.left;
      return left.clamp(10.0, math.max(10.0, size.width - width - 10));
    }

    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutBack, reverseCurve: Curves.easeInCubic);
    final origin = mine ? Alignment.bottomRight : Alignment.bottomLeft;
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned(
            left: side(barWidth),
            top: barTop,
            width: barWidth,
            height: barHeight,
            child: FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: curved,
                alignment: barAbove ? origin : (mine ? Alignment.topRight : Alignment.topLeft),
                child: Frosted(
                  strong: true,
                  radius: BorderRadius.circular(99),
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final (i, r) in chatReactions.indexed)
                        _ReactionButton(
                          choice: r,
                          index: i,
                          animation: animation,
                          selected: current == r.id,
                          color: _reactionColor(c, r.id),
                          onTap: () => onReact(r.id),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: side(menuWidth),
            top: menuTop,
            width: menuWidth,
            child: FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: curved,
                alignment: menuBelow ? (mine ? Alignment.topRight : Alignment.topLeft) : origin,
                child: Frosted(
                  strong: true,
                  radius: BorderRadius.circular(20),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _MenuRow(icon: Icons.reply_rounded, label: 'Reply', onTap: onReply),
                      if (canCopy) _MenuRow(icon: Icons.copy_rounded, label: 'Copy', onTap: onCopy),
                      if (onDelete != null) _MenuRow(icon: Icons.delete_outline_rounded, label: 'Remove', onTap: onDelete!, danger: true),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReactionButton extends StatelessWidget {
  const _ReactionButton({required this.choice, required this.index, required this.animation, required this.selected, required this.color, required this.onTap});

  final Choice choice;
  final int index;
  final Animation<double> animation;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final start = (index * 0.08).clamp(0.0, 0.5);
    final pop = CurvedAnimation(
      parent: animation,
      curve: Interval(start, math.min(1, start + 0.6), curve: Curves.elasticOut),
    );
    return Tooltip(
      message: choice.label,
      child: Semantics(
        button: true,
        selected: selected,
        label: choice.label,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ScaleTransition(
            scale: pop,
            child: AnimatedContainer(
              duration: Motion.fast,
              width: 42,
              height: 42,
              decoration: BoxDecoration(shape: BoxShape.circle, color: selected ? color.withValues(alpha: 0.18) : Colors.transparent),
              child: Icon(choice.icon, size: 26, color: color),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label, required this.onTap, this.danger = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fg = danger ? c.bad : c.ink;
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      highlightColor: c.ink.withValues(alpha: 0.05),
      child: SizedBox(
        height: 52,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(label, style: context.tt.titleSmall?.copyWith(color: fg)),
              ),
              Icon(icon, size: 20, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}

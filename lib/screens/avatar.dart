import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../services/media.dart';
import '../ui/anim.dart';
import '../ui/emoji.dart';
import '../ui/kit.dart';
import '../ui/style.dart';

Future<void> openAvatarStudio(BuildContext context) => open<void>(context, const AvatarStudio());

void seedAvatars(Store store) {
  if (store.profile.map('look').isEmpty) {
    store.update(store.profile, {'look': const AvatarLook(expression: 'grin', color: 0xFF55AAF2).toJson()});
  }
  final partner = store.partnerProfile;
  if (partner != null && partner.map('look').isEmpty) {
    store.update(partner, {'look': const AvatarLook(style: 'doodle', expression: 'heart_eyes', color: 0xFFFF6FB8).toJson()});
  }
}

class AvatarStudio extends StatefulWidget {
  const AvatarStudio({super.key});

  @override
  State<AvatarStudio> createState() => _AvatarStudioState();
}

class _AvatarStudioState extends State<AvatarStudio> {
  final _random = math.Random();
  late AvatarLook _look;
  String _mode = 'emoji';
  String? _photo;
  Uint8List? _cropped;
  ui.Image? _source;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final store = context.read<Store>();
    _look = AvatarLook.of(store.profile, store.myName);
    final photo = store.profile.s('photo');
    if (photo.isNotEmpty) {
      _photo = photo;
      _mode = 'photo';
    }
  }

  bool get _hasPhoto => _cropped != null || _photo != null;

  void _set(AvatarLook look) {
    if (look == _look) return;
    setState(() => _look = look);
  }

  void _surprise() {
    var next = _look;
    while (next == _look) {
      next = AvatarLook(
        style: emojiStyles[_random.nextInt(emojiStyles.length)].id,
        expression: emojiExpressions[_random.nextInt(emojiExpressions.length)].id,
        color: emojiColors[_random.nextInt(emojiColors.length)].value,
        shape: emojiShapes[_random.nextInt(emojiShapes.length)].id,
      );
    }
    Haptic.light();
    setState(() => _look = next);
  }

  Future<void> _pick({required bool camera}) async {
    final media = context.read<Media>();
    setState(() => _busy = true);
    try {
      final ids = await media.pick(camera: camera, single: true, upload: false);
      if (ids.isEmpty) return;
      final id = ids.first;
      final bytes = media.cached(id);
      media.remove(id);
      if (bytes == null) throw StateError('No bytes');
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() => _source = frame.image);
    } catch (_) {
      if (mounted) toast(context, 'That photo could not be opened. Try another one.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _useCrop(Uint8List png) {
    Haptic.success();
    setState(() {
      _cropped = png;
      _source = null;
      _mode = 'photo';
    });
  }

  void _cancelCrop() => setState(() => _source = null);

  void _save() {
    final store = context.read<Store>();
    final media = context.read<Media>();
    final look = _look.toJson();
    if (_mode == 'photo') {
      final bytes = _cropped;
      final id = bytes != null ? media.save(bytes) : _photo;
      if (id == null) return;
      store.update(store.profile, {'photo': id, 'look': look});
    } else {
      store.update(store.profile, {'look': look, 'photo': null});
    }
    Haptic.success();
    final shared = !store.solo && (store.paired || store.isDemo);
    toast(context, shared ? 'Saved. ${store.partnerFirst} sees it too.' : 'Saved. Looking good.');
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final source = _source;
    return AnimatedSwitcher(
      duration: Motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Curves.easeIn,
      child: source != null
          ? _CropStep(key: ObjectKey(source), image: source, onCancel: _cancelCrop, onUse: _useCrop)
          : KeyedSubtree(key: const ValueKey('studio'), child: _studio(context)),
    );
  }

  Widget _studio(BuildContext context) {
    final photoMode = _mode == 'photo';
    return AppPage(
      title: 'Your picture',
      bottom: PrimaryButton(label: 'Save', icon: Icons.check_rounded, onPressed: !_busy && (!photoMode || _hasPhoto) ? _save : null),
      children: [
        _hero(context),
        const SizedBox(height: 18),
        FadeIn(
          index: 1,
          child: Segments<String>(items: const [('emoji', 'Emoji'), ('photo', 'Photo')], value: _mode, onChanged: (v) => setState(() => _mode = v)),
        ),
        AnimatedSwitcher(
          duration: Motion.medium,
          switchInCurve: Motion.curve,
          layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
          child: photoMode
              ? KeyedSubtree(key: const ValueKey('photo'), child: _photoPart(context))
              : KeyedSubtree(key: const ValueKey('emoji'), child: _emojiPart(context)),
        ),
      ],
    );
  }

  Widget _hero(BuildContext context) {
    final c = context.c;
    final showPhoto = _mode == 'photo' && _hasPhoto;
    final tone = Color(_look.color);
    final Widget art = showPhoto
        ? _PhotoCircle(key: ValueKey(_cropped ?? _photo), bytes: _cropped, id: _cropped == null ? _photo : null, size: 150)
        : Emoji(key: const ValueKey('emoji'), look: _look, size: 150, onTap: () {}, label: 'Your picture: ${expressionLabel(_look.expression)}');
    final title = showPhoto ? 'Your photo' : expressionLabel(_look.expression);
    final subtitle = _mode == 'photo'
        ? (_hasPhoto ? 'Your emoji stays as a backup.' : 'No photo yet. Your emoji shows for now.')
        : '${styleLabel(_look.style)}, ${colorLabel(_look.color).toLowerCase()}';
    return Column(
      children: [
        SizedBox(
          height: 200,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedContainer(
                duration: Motion.slow,
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      (showPhoto ? c.accent : tone).withValues(alpha: c.dark ? 0.28 : 0.22),
                      (showPhoto ? c.accent : tone).withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: Motion.medium,
                switchInCurve: Curves.easeOutBack,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(scale: Tween(begin: 0.82, end: 1.0).animate(animation), child: child),
                ),
                child: art,
              ),
            ],
          ),
        ),
        AnimatedSwitcher(
          duration: Motion.fast,
          child: Text(title, key: ValueKey(title), style: context.tt.titleLarge, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 2),
        Text(subtitle, style: context.tt.bodySmall, textAlign: TextAlign.center),
        AnimatedSize(
          duration: Motion.medium,
          curve: Motion.curve,
          child: _mode == 'emoji'
              ? Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: QuietButton(label: 'Surprise me', icon: Icons.casino_rounded, onPressed: _surprise),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _emojiPart(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FadeIn(
        index: 2,
        child: Section(
          title: 'Style',
          child: _Tiles(
            options: emojiStyles,
            selected: _look.style,
            size: 0.66,
            preview: (id) => _look.copyWith(style: id),
            onPick: (id) => _set(_look.copyWith(style: id)),
          ),
        ),
      ),
      AnimatedSize(
        duration: Motion.medium,
        curve: Motion.curve,
        alignment: Alignment.topCenter,
        child: _look.style == 'blur'
            ? Section(
                title: 'Shape',
                child: _Tiles(
                  options: emojiShapes,
                  selected: _look.shape,
                  size: 0.6,
                  preview: (id) => _look.copyWith(shape: id),
                  onPick: (id) => _set(_look.copyWith(shape: id)),
                ),
              )
            : const SizedBox(width: double.infinity),
      ),
      FadeIn(
        index: 3,
        child: Section(
          title: 'Face',
          subtitle: '${emojiExpressions.length} to choose from',
          child: Panel(
            padding: const EdgeInsets.all(10),
            child: _FaceGrid(
              look: _look,
              onPick: (id) => _set(_look.copyWith(expression: id)),
            ),
          ),
        ),
      ),
      FadeIn(
        index: 4,
        child: Section(
          title: 'Colour',
          child: _Colours(
            look: _look,
            onPick: (value) => _set(_look.copyWith(color: value)),
          ),
        ),
      ),
      const SizedBox(height: 8),
    ],
  );

  Widget _photoPart(BuildContext context) {
    final c = context.c;
    final media = context.read<Media>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Section(
          title: 'Photo',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: SecondaryButton(label: 'Choose a photo', icon: Icons.photo_library_rounded, onPressed: _busy ? null : () => _pick(camera: false)),
                  ),
                  if (media.hasCamera) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: SecondaryButton(label: 'Take a photo', icon: Icons.photo_camera_rounded, onPressed: _busy ? null : () => _pick(camera: true)),
                    ),
                  ],
                ],
              ),
              AnimatedSize(
                duration: Motion.fast,
                child: _busy
                    ? const Padding(
                        padding: EdgeInsets.only(top: 18),
                        child: Center(child: Loader()),
                      )
                    : const SizedBox(width: double.infinity),
              ),
              const SizedBox(height: 12),
              Text('You can move and zoom it next. It is saved as a small round picture.', style: context.tt.bodySmall),
            ],
          ),
        ),
        Section(
          title: 'Backup',
          child: Panel(
            onTap: () => setState(() => _mode = 'emoji'),
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(
              children: [
                Emoji(look: _look, size: 44, animate: false),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Your emoji', style: context.tt.titleSmall),
                      const SizedBox(height: 2),
                      Text('Shows while the photo loads. Tap to change it.', style: context.tt.bodySmall),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.faint),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _Tiles extends StatelessWidget {
  const _Tiles({required this.options, required this.selected, required this.size, required this.preview, required this.onPick});

  final List<EmojiOption> options;
  final String selected;
  final double size;
  final AvatarLook Function(String id) preview;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = 10.0;
      final w = (box.maxWidth - gap * 3) / 4;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final o in options)
            SizedBox(
              width: w,
              child: _Tile(
                label: o.label,
                selected: o.id == selected,
                onTap: () => onPick(o.id),
                child: Emoji(look: preview(o.id), size: math.min(w * size, 76), animate: false),
              ),
            ),
        ],
      );
    },
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.selected, required this.onTap, required this.child});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        radius: 22,
        child: AnimatedContainer(
          duration: Motion.medium,
          curve: Motion.curve,
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
          decoration: BoxDecoration(
            color: Color.alphaBlend(selected ? c.tint : c.glass, c.surface),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: selected ? c.accent : c.edge, width: selected ? 2.2 : 1),
            boxShadow: selected ? [BoxShadow(color: c.accent.withValues(alpha: 0.22), blurRadius: 18, offset: const Offset(0, 6))] : c.lift,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(scale: selected ? 1.06 : 0.96, duration: Motion.medium, curve: Curves.easeOutBack, child: child),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tt.labelMedium?.copyWith(color: selected ? c.accent : c.ink, fontWeight: selected ? FontWeight.w700 : FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FaceGrid extends StatelessWidget {
  const _FaceGrid({required this.look, required this.onPick});

  final AvatarLook look;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = 6.0;
      final cols = math.max(5, (box.maxWidth / 72).floor());
      final cell = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final e in emojiExpressions)
            _FaceCell(
              look: look.copyWith(expression: e.id),
              label: e.label,
              size: cell,
              selected: e.id == look.expression,
              onTap: () => onPick(e.id),
            ),
        ],
      );
    },
  );
}

class _FaceCell extends StatelessWidget {
  const _FaceCell({required this.look, required this.label, required this.size, required this.selected, required this.onTap});

  final AvatarLook look;
  final String label;
  final double size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              Haptic.light();
              onTap();
            },
            child: AnimatedContainer(
              duration: Motion.medium,
              curve: Motion.curve,
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: selected ? c.tint : Colors.transparent,
                borderRadius: BorderRadius.circular(size * 0.32),
                border: Border.all(color: selected ? c.accent : Colors.transparent, width: 2),
              ),
              child: Center(
                child: AnimatedScale(
                  scale: selected ? 1.08 : 0.92,
                  duration: Motion.medium,
                  curve: Curves.easeOutBack,
                  child: Emoji(look: look, size: size * 0.74, animate: false),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Colours extends StatelessWidget {
  const _Colours({required this.look, required this.onPick});

  final AvatarLook look;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = 10.0;
      const cols = 7;
      final size = math.min(50.0, (box.maxWidth - gap * (cols - 1)) / cols);
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final e in emojiColors) _Dot(color: e.color, label: e.label, size: size, selected: e.value == look.color, onTap: () => onPick(e.value)),
        ],
      );
    },
  );
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, required this.label, required this.size, required this.selected, required this.onTap});

  final Color color;
  final String label;
  final double size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final light = Color.lerp(color, Colors.white, 0.35)!;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        radius: size,
        child: AnimatedContainer(
          duration: Motion.medium,
          curve: Motion.curve,
          width: size,
          height: size,
          padding: EdgeInsets.all(selected ? 4 : 0),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: selected ? c.accent : Colors.transparent, width: 2.4),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [light, color]),
              boxShadow: [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: AnimatedOpacity(
              duration: Motion.fast,
              opacity: selected ? 1 : 0,
              child: Icon(Icons.check_rounded, color: Colors.white, size: size * 0.42),
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoCircle extends StatelessWidget {
  const _PhotoCircle({super.key, this.bytes, this.id, required this.size});

  final Uint8List? bytes;
  final String? id;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final data = bytes;
    final media = id;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: c.sunken,
        border: Border.all(color: Colors.white, width: 4),
        boxShadow: c.lift,
      ),
      child: ClipOval(
        child: data != null
            ? Image.memory(data, fit: BoxFit.cover, gaplessPlayback: true, width: size, height: size)
            : (media != null ? Photo(media) : const SizedBox.shrink()),
      ),
    );
  }
}

class _CropStep extends StatefulWidget {
  const _CropStep({super.key, required this.image, required this.onCancel, required this.onUse});

  final ui.Image image;
  final VoidCallback onCancel;
  final ValueChanged<Uint8List> onUse;

  @override
  State<_CropStep> createState() => _CropStepState();
}

class _CropStepState extends State<_CropStep> {
  static const _inset = 28.0;
  static const _maxZoom = 5.0;

  double _zoom = 1;
  Offset _pan = Offset.zero;
  double _startZoom = 1;
  Offset _startPan = Offset.zero;
  Offset _startFocal = Offset.zero;
  double _side = 320;
  bool _busy = false;

  double get _circle => _side - _inset;

  double get _base => _circle / math.min(widget.image.width, widget.image.height);

  Offset _clamp(Offset pan, double scale) {
    final mx = math.max(0.0, (widget.image.width * scale - _circle) / 2);
    final my = math.max(0.0, (widget.image.height * scale - _circle) / 2);
    return Offset(pan.dx.clamp(-mx, mx), pan.dy.clamp(-my, my));
  }

  void _apply(double zoom, Offset pan) {
    final z = zoom.clamp(1.0, _maxZoom);
    setState(() {
      _zoom = z;
      _pan = _clamp(pan, _base * z);
    });
  }

  void _zoomAt(double zoom, Offset focal) {
    final z = zoom.clamp(1.0, _maxZoom);
    final point = (focal - _pan) / (_base * _zoom);
    _apply(z, focal - point * (_base * z));
  }

  Offset _local(Offset position) => position - Offset(_side / 2, _side / 2);

  void _scroll(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (e) {
      final s = e as PointerScrollEvent;
      _zoomAt(_zoom * math.exp(-s.scrollDelta.dy / 300), _local(s.localPosition));
    });
  }

  Future<void> _use() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      const out = 512;
      final image = widget.image;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(const Rect.fromLTWH(0, 0, 512, 512), Paint()..color = Colors.white);
      canvas.scale(out / _circle);
      canvas.translate(_circle / 2 + _pan.dx, _circle / 2 + _pan.dy);
      canvas.scale(_base * _zoom);
      canvas.drawImage(image, Offset(-image.width / 2, -image.height / 2), Paint()..filterQuality = FilterQuality.high);
      final picture = recorder.endRecording();
      final rendered = await picture.toImage(out, out);
      picture.dispose();
      final data = await rendered.toByteData(format: ui.ImageByteFormat.png);
      rendered.dispose();
      if (data == null) throw StateError('No data');
      if (!mounted) return;
      widget.onUse(data.buffer.asUint8List());
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      toast(context, 'That did not work. Try again.');
    }
  }

  @override
  void dispose() {
    widget.image.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !_busy) widget.onCancel();
    },
    child: _page(context),
  );

  Widget _page(BuildContext context) {
    final c = context.c;
    return AppPage(
      title: 'Move and zoom',
      bottom: Row(
        children: [
          Expanded(
            child: SecondaryButton(label: 'Cancel', onPressed: _busy ? null : widget.onCancel),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: PrimaryButton(label: 'Use photo', icon: Icons.check_rounded, loading: _busy, onPressed: _use),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(pagePad, 4, pagePad, 12),
        child: Column(
          children: [
            Text(
              'Drag to move. Pinch or scroll to zoom.',
              textAlign: TextAlign.center,
              style: context.tt.bodyMedium?.copyWith(color: c.muted),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final side = math.max(160.0, math.min(math.min(box.maxWidth, box.maxHeight), 440.0));
                  if (side != _side) {
                    final k = (side - _inset) / _circle;
                    _side = side;
                    _pan = _clamp(_pan * k, _base * _zoom);
                  }
                  return Center(
                    child: SizedBox.square(
                      dimension: side,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: Listener(
                          onPointerSignal: _scroll,
                          child: GestureDetector(
                            onScaleStart: (d) {
                              _startZoom = _zoom;
                              _startPan = _pan;
                              _startFocal = _local(d.localFocalPoint);
                            },
                            onScaleUpdate: (d) {
                              final z = (_startZoom * d.scale).clamp(1.0, _maxZoom);
                              final point = (_startFocal - _startPan) / (_base * _startZoom);
                              _apply(z, _local(d.localFocalPoint) - point * (_base * z));
                            },
                            onDoubleTap: () => _zoomAt(_zoom > 1.6 ? 1 : 2.2, Offset.zero),
                            child: CustomPaint(
                              size: Size.square(side),
                              painter: _CropPainter(
                                image: widget.image,
                                scale: _base * _zoom,
                                pan: _pan,
                                circle: _circle,
                                backdrop: c.dark ? const Color(0xFF0E0B0F) : const Color(0xFF221C22),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.zoom_out_rounded, color: c.muted, size: 20),
                Expanded(
                  child: Slider(value: _zoom, min: 1, max: _maxZoom, label: 'Zoom', onChanged: (v) => _zoomAt(v, Offset.zero)),
                ),
                Icon(Icons.zoom_in_rounded, color: c.muted, size: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CropPainter extends CustomPainter {
  _CropPainter({required this.image, required this.scale, required this.pan, required this.circle, required this.backdrop});

  final ui.Image image;
  final double scale;
  final Offset pan;
  final double circle;
  final Color backdrop;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Offset.zero & size;
    canvas.drawRect(full, Paint()..color = backdrop);
    final center = size.center(Offset.zero);
    canvas.save();
    canvas.translate(center.dx + pan.dx, center.dy + pan.dy);
    canvas.scale(scale);
    canvas.drawImage(image, Offset(-image.width / 2, -image.height / 2), Paint()..filterQuality = FilterQuality.medium);
    canvas.restore();
    final hole = Rect.fromCircle(center: center, radius: circle / 2);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(full)
        ..addOval(hole),
      Paint()..color = Colors.black.withValues(alpha: 0.52),
    );
    canvas.drawCircle(
      center,
      circle / 2,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_CropPainter old) => old.image != image || old.scale != scale || old.pan != pan || old.circle != circle || old.backdrop != backdrop;
}

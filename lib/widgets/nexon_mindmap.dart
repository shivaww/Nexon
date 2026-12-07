part of 'nexon_chart.dart';

// Interactive mind map.
// Drag a node to move it. Edges are rebuilt from live node positions on every
// frame, so the connecting lines follow like threads. Drag empty space to pan,
// pinch to zoom, double-tap to reset the view.

TextStyle _mmTextStyle(_ChartTheme t, Color color) => TextStyle(
      fontFamily: t.uiFamily,
      color: color,
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 1.2,
    );

class _MmBox {
  final String label;
  final int level;
  final Size size;
  const _MmBox(this.label, this.level, this.size);
}

class _DraggableMindMap extends StatefulWidget {
  final _ChartData data;
  final _ChartTheme t;
  final bool interactive;
  const _DraggableMindMap({required this.data, required this.t, this.interactive = true});

  @override
  State<_DraggableMindMap> createState() => _DraggableMindMapState();
}

class _DraggableMindMapState extends State<_DraggableMindMap> {
  static const double _gapX = 22, _gapY = 64, _margin = 28;
  static const double _minZoom = 0.3, _maxZoom = 3.0;

  final Map<String, _MmBox> _boxes = {};
  final Map<String, Offset> _pos = {};
  final List<String> _order = [];
  Size _world = Size.zero;
  Size _viewport = Size.zero;
  Offset _pan = Offset.zero;
  double _zoom = 1.0;
  double _lastScale = 1.0;
  String? _dragId;
  Offset _grab = Offset.zero;
  bool _ready = false;

  String _sig(_ChartData d) {
    final n = d.nodes.map((x) => x.id.toString() + ':' + x.label).join('|');
    final e = d.edges.map((x) => x.from.toString() + '>' + x.to.toString()).join('|');
    return n + '#' + e;
  }

  @override
  void didUpdateWidget(covariant _DraggableMindMap old) {
    super.didUpdateWidget(old);
    // Only re-layout when the map content really changed, so user-moved
    // positions survive ordinary parent rebuilds.
    if (_sig(old.data) != _sig(widget.data)) _ready = false;
  }

  Map<String, int> _levels() {
    final d = widget.data;
    final inDeg = <String, int>{for (final n in d.nodes) n.id: 0};
    final out = <String, List<String>>{for (final n in d.nodes) n.id: <String>[]};
    for (final e in d.edges) {
      if (out.containsKey(e.from) && inDeg.containsKey(e.to)) {
        out[e.from]!.add(e.to);
        inDeg[e.to] = inDeg[e.to]! + 1;
      }
    }
    final lv = <String, int>{};
    final q = <String>[];
    for (final n in d.nodes) {
      if (inDeg[n.id] == 0) {
        lv[n.id] = 0;
        q.add(n.id);
      }
    }
    if (q.isEmpty) {
      lv[d.nodes.first.id] = 0;
      q.add(d.nodes.first.id);
    }
    var i = 0;
    while (i < q.length) {
      final cur = q[i++];
      for (final c in out[cur]!) {
        if (!lv.containsKey(c)) {
          lv[c] = lv[cur]! + 1;
          q.add(c);
        }
      }
    }
    for (final n in d.nodes) {
      lv.putIfAbsent(n.id, () => 0);
    }
    return lv;
  }

  // Lay nodes out on a virtual canvas that may be wider than the screen.
  void _layout(Size vp) {
    _boxes.clear();
    _pos.clear();
    _order.clear();
    final nodes = widget.data.nodes;
    if (nodes.isEmpty) {
      _world = vp;
      return;
    }
    final lv = _levels();
    final tp = TextPainter(textDirection: TextDirection.ltr, textAlign: TextAlign.center);
    final rows = <int, List<String>>{};
    for (final n in nodes) {
      tp.text = TextSpan(text: n.label, style: _mmTextStyle(widget.t, widget.t.ink));
      tp.layout(maxWidth: 150);
      final size = Size(math.max(64.0, tp.width + 24), tp.height + 16);
      _boxes[n.id] = _MmBox(n.label, lv[n.id]!, size);
      rows.putIfAbsent(lv[n.id]!, () => <String>[]).add(n.id);
      _order.add(n.id);
    }
    final maxLvl = rows.keys.reduce(math.max);
    double worldW = vp.width;
    final rowW = <int, double>{};
    for (final r in rows.entries) {
      final w = r.value.fold<double>(0, (s, id) => s + _boxes[id]!.size.width) +
          _gapX * (r.value.length - 1);
      rowW[r.key] = w;
      worldW = math.max(worldW, w + _margin * 2);
    }
    double y = _margin;
    for (var l = 0; l <= maxLvl; l++) {
      final ids = rows[l] ?? const <String>[];
      final h = ids.fold<double>(0, (m, id) => math.max(m, _boxes[id]!.size.height));
      var x = (worldW - (rowW[l] ?? 0)) / 2;
      for (final id in ids) {
        final w = _boxes[id]!.size.width;
        _pos[id] = Offset(x + w / 2, y + h / 2);
        x += w + _gapX;
      }
      y += h + _gapY;
    }
    _world = Size(worldW, math.max(vp.height, y - _gapY + _margin));
    _fit(vp);
  }

  // Initial view: whole map visible, but never shrunk below a readable size.
  void _fit(Size vp) {
    final z = math.min(1.0, math.min(vp.width / _world.width, vp.height / _world.height));
    _zoom = z.clamp(widget.interactive ? 0.55 : 0.25, 1.0).toDouble();
    _pan = Offset(
      (vp.width - _world.width * _zoom) / 2,
      math.max(0.0, (vp.height - _world.height * _zoom) / 2),
    );
  }

  Offset _toWorld(Offset p) => (p - _pan) / _zoom;

  String? _hit(Offset w) {
    for (var i = _order.length - 1; i >= 0; i--) {
      final id = _order[i];
      final c = _pos[id];
      final b = _boxes[id];
      if (c == null || b == null) continue;
      final r = Rect.fromCenter(center: c, width: b.size.width, height: b.size.height);
      if (r.inflate(8).contains(w)) return id;
    }
    return null;
  }

  void _onStart(ScaleStartDetails d) {
    _lastScale = 1.0;
    final id = d.pointerCount == 1 ? _hit(_toWorld(d.localFocalPoint)) : null;
    setState(() {
      _dragId = id;
      if (id != null) {
        _grab = _toWorld(d.localFocalPoint) - _pos[id]!;
        _order.remove(id);
        _order.add(id); // bring the grabbed node to the front
      }
    });
  }

  void _onUpdate(ScaleUpdateDetails d) {
    setState(() {
      final id = _dragId;
      if (id != null && d.pointerCount == 1) {
        _pos[id] = _toWorld(d.localFocalPoint) - _grab;
        return;
      }
      _dragId = null;
      final nz = (_zoom * d.scale / _lastScale).clamp(_minZoom, _maxZoom).toDouble();
      _lastScale = d.scale;
      final f = d.localFocalPoint;
      _pan = f - (f - _pan) * (nz / _zoom) + d.focalPointDelta;
      _zoom = nz;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final vp = Size(
        c.maxWidth.isFinite ? c.maxWidth : 320,
        c.maxHeight.isFinite ? c.maxHeight : 360,
      );
      if (!_ready || vp != _viewport) {
        _viewport = vp;
        _layout(vp);
        _ready = true;
      }
      return ClipRect(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: _onStart,
          onScaleUpdate: _onUpdate,
          onScaleEnd: (_) => setState(() => _dragId = null),
          onDoubleTap: () => setState(() => _fit(_viewport)),
          child: CustomPaint(
            size: vp,
            painter: _MindMapPainter(
              data: widget.data,
              t: widget.t,
              boxes: _boxes,
              pos: _pos,
              order: _order,
              pan: _pan,
              zoom: _zoom,
              dragId: _dragId,
            ),
          ),
        ),
      );
    });
  }
}

class _MindMapPainter extends CustomPainter {
  final _ChartData data;
  final _ChartTheme t;
  final Map<String, _MmBox> boxes;
  final Map<String, Offset> pos;
  final List<String> order;
  final Offset pan;
  final double zoom;
  final String? dragId;

  _MindMapPainter({
    required this.data,
    required this.t,
    required this.boxes,
    required this.pos,
    required this.order,
    required this.pan,
    required this.zoom,
    required this.dragId,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (pos.isEmpty) return;
    canvas.save();
    canvas.translate(pan.dx, pan.dy);
    canvas.scale(zoom);
    _paintEdges(canvas);
    _paintNodes(canvas);
    canvas.restore();
  }

  // Edges are recomputed from current positions every frame: they can never
  // detach, and they re-route to the nearest sides as nodes move around.
  void _paintEdges(Canvas canvas) {
    final idle = Paint()
      ..color = t.muted.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final live = Paint()
      ..color = t.series(0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    for (final e in data.edges) {
      final a = pos[e.from];
      final b = pos[e.to];
      final sa = boxes[e.from]?.size;
      final sb = boxes[e.to]?.size;
      if (a == null || b == null || sa == null || sb == null) continue;
      final dx = b.dx - a.dx;
      final dy = b.dy - a.dy;
      late Offset p1, p2, c1, c2;
      if (dy.abs() >= dx.abs() * 0.6) {
        final s = dy >= 0 ? 1.0 : -1.0;
        p1 = Offset(a.dx, a.dy + s * sa.height / 2);
        p2 = Offset(b.dx, b.dy - s * sb.height / 2);
        final k = math.max(24.0, (p2.dy - p1.dy).abs() * 0.5);
        c1 = Offset(p1.dx, p1.dy + s * k);
        c2 = Offset(p2.dx, p2.dy - s * k);
      } else {
        final s = dx >= 0 ? 1.0 : -1.0;
        p1 = Offset(a.dx + s * sa.width / 2, a.dy);
        p2 = Offset(b.dx - s * sb.width / 2, b.dy);
        final k = math.max(24.0, (p2.dx - p1.dx).abs() * 0.5);
        c1 = Offset(p1.dx + s * k, p1.dy);
        c2 = Offset(p2.dx - s * k, p2.dy);
      }
      final path = Path()
        ..moveTo(p1.dx, p1.dy)
        ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
      canvas.drawPath(path, (e.from == dragId || e.to == dragId) ? live : idle);
    }
  }

  void _paintNodes(Canvas canvas) {
    final tp = TextPainter(textDirection: TextDirection.ltr, textAlign: TextAlign.center);
    for (final id in order) {
      final p = pos[id];
      final b = boxes[id];
      if (p == null || b == null) continue;
      final root = b.level == 0;
      final grabbed = id == dragId;
      final fill = root ? t.series(0) : t.surface;
      final rect = Rect.fromCenter(center: p, width: b.size.width, height: b.size.height);
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(8));
      if (grabbed) {
        canvas.drawRRect(
          rrect.shift(const Offset(0, 4)),
          Paint()
            ..color = const Color(0x33000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
      canvas.drawRRect(rrect, Paint()..color = fill);
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = grabbed ? t.series(0) : (root ? fill : t.muted.withValues(alpha: 0.8))
          ..style = PaintingStyle.stroke
          ..strokeWidth = grabbed ? 2.0 : 1.2,
      );
      tp.text = TextSpan(text: b.label, style: _mmTextStyle(t, root ? t.textOn(fill) : t.ink));
      tp.layout(maxWidth: b.size.width - 16);
      tp.paint(canvas, Offset(p.dx - tp.width / 2, p.dy - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _MindMapPainter old) => true;
}

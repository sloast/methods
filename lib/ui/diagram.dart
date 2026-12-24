import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:methods/core/method.dart';
import 'package:methods/util/util.dart';

class MethodDiagramViewer extends StatefulWidget {
  const MethodDiagramViewer({super.key, required this.parsedMethod});

  final ParsedMethod parsedMethod;

  @override
  State<StatefulWidget> createState() => MethodDiagramViewerState();
}

class MethodDiagramViewerState extends State<MethodDiagramViewer>
    with SingleTickerProviderStateMixin {
  static const List<Tab> tabs = [Tab(text: "Grid"), Tab(text: "Line")];

  late TabController _tabController;

  double scale = 1;
  double scaleOffset = 1;
  int? focusBell;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(vsync: this, length: tabs.length);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final grid = _tabController.index == 0;

    final focusButtons = widget.parsedMethod.insideBells.indexed.map((t) {
      final (i, n) = t;
      final bgColor = MethodPainter.color(i, bg: focusBell != n);
      return Expanded(
        child: Container(
          decoration: BoxDecoration(color: bgColor),
          child: Material(
            type: .transparency,
            child: InkWell(
              onTap: () {
                setState(() {
                  focusBell = focusBell == n ? null : n;
                });
              },
              child: SafeArea(
                child: Container(
                  alignment: .center,
                  height: 64,
                  child: Text(
                    placeBellChars[n],
                    style: context.textTheme.headlineLarge?.copyWith(
                      fontWeight: .bold,
                      color: focusBell == n
                          ? textColourOn(bgColor)
                          : MethodPainter.color(i),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }).toList();

    return Column(
      children: [
        TabBar(
          controller: _tabController,
          onTap: (_) {
            setState(() {});
          },
          tabs: tabs,
        ),
        Expanded(
          child: GestureDetector(
            onScaleStart: (d) {
              scaleOffset = scale - 1;
            },
            onScaleUpdate: (d) {
              setState(() {
                scale = clampDouble(d.verticalScale + scaleOffset, 0.2, 1.0);
              });
            },
            onScaleEnd: (d) {},
            onDoubleTap: () {
              setState(() {
                scale = scale > 0.8 ? 0.25 : 1.0;
              });
            },
            child: grid
                ? Container(
                    alignment: .topCenter,
                    child: MethodDiagram.grid(
                      method: widget.parsedMethod,
                      focusBell: focusBell,
                    ),
                  )
                : ListView(
                    padding: .all(16),
                    children: [
                      Container(
                        alignment: .topCenter,
                        child: MethodDiagram.line(
                          method: widget.parsedMethod,
                          focusBell: focusBell,
                          scale: scale,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        Row(children: focusButtons),
      ],
    );
  }
}

class MethodDiagram extends StatelessWidget {
  const MethodDiagram({
    super.key,
    required this.method,
    required this.leadLength,
    required this.huntBells,
    required this.insideBells,
    this.focusBell,
    this.showUnfocused = true,
    this.drawLeadEnds = true,
    this.hideTreble = false,
    this.scale = 1.0,
  });

  MethodDiagram.grid({
    Key? key,
    required ParsedMethod method,
    required int? focusBell,
  }) : this(
         key: key,
         method: method.rows.toList(),
         leadLength: method.length,
         huntBells: method.huntBells,
         insideBells: method.insideBells,
         focusBell: focusBell,
       );

  MethodDiagram.line({
    Key? key,
    required ParsedMethod method,
    int? focusBell,
    double scale = 1.0,
  }) : this(
         key: key,
         method: method.plainCourse.toList(),
         leadLength: method.length,
         huntBells: method.huntBells,
         insideBells:
             focusBell.map((x) => [x]) ?? method.insideBells.sublist(0, 1),
         focusBell: focusBell,
         scale: scale,
       );

  MethodDiagram.review({
    Key? key,
    required ParsedMethod method,
    required int placeBell,
    required int step,
    bool drawLeadEnds = true,
    bool hideTreble = false,
  }) : this(
         key: key,
         method: method.rows.take(step + 1).followedBy([
           List.filled(method.stage, -1),
         ]).toList(),
         leadLength: step >= method.length - 1 ? method.length : 0,
         huntBells: method.huntBells,
         insideBells: method.insideBells,
         focusBell: placeBell,
         showUnfocused: false,
         drawLeadEnds: drawLeadEnds,
         hideTreble: hideTreble,
       );

  final List<List<int>> method;
  final int leadLength;
  final List<int> huntBells;
  final List<int> insideBells;
  final int? focusBell;
  final bool showUnfocused;
  final bool drawLeadEnds;
  final bool hideTreble;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final stage = method.isNotEmpty ? method[0].length : 2;

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 30.0 * stage),
      child: AspectRatio(
        aspectRatio: method.isNotEmpty ? stage / method.length / scale : 1,
        child: CustomPaint(
          painter: MethodPainter(
            method: method,
            leadLength: leadLength,
            huntBells: huntBells,
            insideBells: insideBells,
            focusBell: focusBell,
            showUnfocused: showUnfocused,
            drawLeadEnds: drawLeadEnds,
            hideTreble: hideTreble,
            alpha: scale,
            colorScheme: Theme.of(context).colorScheme,
          ),
        ),
      ),
    );
  }
}

class MethodPainter extends CustomPainter {
  const MethodPainter({
    required this.method,
    required this.leadLength,
    required this.huntBells,
    required this.insideBells,
    required this.focusBell,
    required this.showUnfocused,
    required this.drawLeadEnds,
    required this.hideTreble,
    required this.alpha,
    required this.colorScheme,
  });

  final List<List<int>> method;
  final int leadLength;
  final List<int> huntBells;
  final List<int> insideBells;
  final int? focusBell;
  final bool showUnfocused;
  final bool drawLeadEnds;
  final bool hideTreble;
  final double alpha;
  final ColorScheme colorScheme;

  static final colors = [
    Colors.blue,
    Colors.green,
    Colors.amber,
    Colors.orange.shade700,
    Colors.deepPurpleAccent,
    Colors.teal,
    Colors.cyan.shade200,
    Colors.yellow,
    Colors.lightGreen.shade300,
    Colors.indigo,
    Colors.purple,
    Colors.brown,
    Colors.red,
    Colors.lime,
    Colors.pink,
    Colors.deepOrange,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (method.isEmpty || method[0].isEmpty) return;
    final stage = method[0].length;

    final xinc = size.width / stage;
    final yinc = size.height / method.length;
    final xstart = xinc / 2;
    final ystart = yinc / 2;

    final scale = min(xinc, yinc);

    final double thinStroke = max(scale / 15, 1);
    final double thickStroke = max(scale / 5, 2);

    final paint = Paint()
      ..color = Colors.grey.shade800
      ..style = .stroke
      ..strokeCap = .round
      ..strokeWidth = thinStroke
      ..strokeJoin = .miter
      ..strokeMiterLimit = xstart;

    final path = Path();

    if (!showUnfocused) {
      // vertical guide lines
      for (int i = 0; i < stage; i++) {
        final double x = xstart + xinc * i;
        path.moveTo(x, ystart);
        path.lineTo(x, ystart + yinc * (method.length - 1));
        canvas.drawPath(path, paint);
        path.reset();
      }
    } else if (alpha > 0.5) {
      final textPainter = TextPainter(textDirection: .ltr);
      final textStyle = TextStyle(
        color:
            Color.lerp(
              Colors.transparent,
              colorScheme.onSurface,
              alpha * 2 - 1,
            ) ??
            colorScheme.onSurface,
        fontSize: scale * 0.75,
        fontWeight: .w400,
      );
      for (int n = 0; n < stage; n++) {
        if (huntBells.contains(n) || insideBells.contains(n)) {
          continue;
        }
        for (final (i, r) in method.indexed) {
          final e = r.indexOf(n);
          if (i == -1) continue;

          textPainter.text = TextSpan(
            text: placeBellChars[n],
            style: textStyle,
          );

          final x = xstart + xinc * e;
          final y = ystart + yinc * i;

          textPainter.layout();
          textPainter.paint(
            canvas,
            .new(x - textPainter.width / 2, y - textPainter.height / 2),
          );
        }
      }
    }

    // horizontal lines at lead end
    if (drawLeadEnds && leadLength > 0) {
      paint.color =
          Color.lerp(Colors.transparent, colorScheme.onSurface, alpha) ??
          colorScheme.onSurface;
      for (int i = leadLength; i < method.length - 1; i += leadLength) {
        final y = yinc * i;
        path.moveTo(0, y);
        path.lineTo(size.width, y);
        canvas.drawPath(path, paint);
        path.reset();
      }
    }

    void drawBlueline(int n, [bool isHuntBell = false]) {
      double y = ystart - yinc;
      bool first = true;
      bool active = false;
      for (final row in method) {
        y += yinc;
        var inx = row.indexOf(n);
        final x = xstart + xinc * inx;

        if (inx == -1) {
          canvas.drawPath(path, paint);
          path.reset();
          first = true;
          continue;
        }

        if ((isHuntBell &&
            hideTreble &&
            !((inx > 0 && insideBells.contains(row[inx - 1])) ||
                (inx + 1 < row.length &&
                    insideBells.contains(row[inx + 1]))))) {
          first = false;
          if (active) {
            path.lineTo(x, y);
            canvas.drawPath(path, paint);
            active = false;
          }
          path.reset();
          path.moveTo(x, y);

          continue;
        }

        active = true;

        if (first) {
          path.moveTo(x, y);
          first = false;
        }
        path.lineTo(x, y);
      }

      canvas.drawPath(path, paint);
      path.reset();
    }

    for (final (i, n) in huntBells.indexed) {
      final hue = 360 - (i / huntBells.length) * 80;
      paint.color = HSVColor.fromAHSV(1, hue, 1, 1).toColor();
      drawBlueline(n, true);
    }

    bool focus(int n) => focusBell == null || n == focusBell;

    if (showUnfocused) {
      paint.strokeWidth = thinStroke;
      for (final (i, n) in insideBells.indexed.where((e) => !focus(e.$2))) {
        paint.color = color(i, bg: true);
        drawBlueline(n);
      }
    }

    paint.strokeWidth = thickStroke;
    for (final (i, n) in insideBells.indexed.where((e) => focus(e.$2))) {
      paint.color = color(i);
      drawBlueline(n);
    }
  }

  static Color color(int i, {bool bg = false}) =>
      bg ? Color.lerp(colors[i], Colors.grey.shade800, .8)! : colors[i];

  @override
  bool shouldRepaint(MethodPainter oldDelegate) {
    return oldDelegate.method != method ||
        oldDelegate.huntBells != huntBells ||
        oldDelegate.insideBells != insideBells ||
        oldDelegate.leadLength != leadLength ||
        oldDelegate.showUnfocused != showUnfocused ||
        oldDelegate.alpha != alpha;
  }
}

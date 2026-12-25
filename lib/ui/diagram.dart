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

    final focusButtons = widget.parsedMethod.insideBells.map((n) {
      final bgColor = MethodPainter.color(n, bg: focusBell != n);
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
                          : MethodPainter.color(n),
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
    required this.focusBells,
    this.showUnfocused = true,
    this.drawNums = false,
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
         focusBells: focusBell.map((x) => [x]) ?? method.insideBells,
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
         focusBells:
             focusBell.map((x) => [x]) ?? method.insideBells.sublist(0, 1),
         drawNums: true,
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
         focusBells: [placeBell],
         showUnfocused: false,
         drawLeadEnds: drawLeadEnds,
         hideTreble: hideTreble,
       );

  final List<List<int>> method;
  final int leadLength;
  final List<int> huntBells;
  final List<int> focusBells;
  final bool showUnfocused;
  final bool drawNums;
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
            focusBells: focusBells,
            showUnfocused: showUnfocused,
            drawNums: drawNums,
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
    required this.focusBells,
    required this.showUnfocused,
    required this.drawNums,
    required this.drawLeadEnds,
    required this.hideTreble,
    required this.alpha,
    required this.colorScheme,
  });

  final List<List<int>> method;
  final int leadLength;
  final List<int> huntBells;
  final List<int> focusBells;
  final bool showUnfocused;
  final bool drawNums;
  final bool drawLeadEnds;
  final bool hideTreble;
  final double alpha;
  final ColorScheme colorScheme;

  static final colors = [
    Colors.red,
    Colors.blue,
    Colors.green,
    Colors.amber,
    Colors.orange.shade700,
    Colors.deepPurpleAccent,
    Colors.cyan.shade200,
    Colors.teal,
    Colors.lightGreen.shade300,
    Colors.brown,
    Colors.indigo,
    Colors.purple,
    Colors.lime,
    Colors.pink,
    Colors.yellow,
    Colors.deepOrange,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (method.isEmpty || method[0].isEmpty) return;
    final stage = method[0].length;

    final unfocusedBells = List.generate(
      stage,
      (i) => i,
    ).where((n) => !(huntBells.contains(n) || focusBells.contains(n))).toList();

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
    } else if (alpha > 0.5 && drawNums) {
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
      for (final int n in unfocusedBells) {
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
            !((inx > 0 && focusBells.contains(row[inx - 1])) ||
                (inx + 1 < row.length && focusBells.contains(row[inx + 1]))))) {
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

    if (showUnfocused && !drawNums) {
      paint.strokeWidth = thinStroke;
      for (final n in unfocusedBells) {
        paint.color = color(n, bg: true);
        drawBlueline(n);
      }
    }

    paint.strokeWidth = thickStroke;
    for (final n in focusBells) {
      paint.color = color(n);
      drawBlueline(n);
    }
  }

  static Color color(int n, {bool bg = false}) =>
      bg ? Color.lerp(colors[n], Colors.grey.shade800, .85)! : colors[n];

  @override
  bool shouldRepaint(MethodPainter oldDelegate) {
    return oldDelegate.method != method ||
        oldDelegate.leadLength != leadLength ||
        oldDelegate.huntBells != huntBells ||
        oldDelegate.focusBells != focusBells ||
        oldDelegate.showUnfocused != showUnfocused ||
        oldDelegate.drawNums != drawNums ||
        oldDelegate.drawLeadEnds != drawLeadEnds ||
        oldDelegate.hideTreble != hideTreble ||
        oldDelegate.alpha != alpha ||
        oldDelegate.colorScheme != colorScheme;
  }
}

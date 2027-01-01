import 'dart:collection';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:methods/core/review.dart';
import 'package:methods/ui/method.dart';
import 'package:provider/provider.dart';

import '../core/method.dart';
import '../core/model.dart';
import '../core/prefs.dart';
import '../db/repo.dart';
import '../util/util.dart';

import 'diagram.dart';

class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key});

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  late final Repository repo = context.read();
  late final Prefs prefs = context.read();
  late final fsrs.Scheduler scheduler = context.read();

  Method? get method => controller?.method;
  ParsedMethod? get parsedMethod => controller?.parsed;

  ReviewController? controller;

  Future<void> nextCard() async {
    final next = await repo.nextCard();
    if (next == null) {
      if (mounted) {
        context.pop();
        snackbar(context, "No more reviews");
      }
      return;
    }
    final (c, m) = next;

    setState(() {
      controller = ReviewController(
        repo: repo,
        prefs: prefs,
        scheduler: scheduler,
        method: m,
        card: c,
        onSave: () => nextCard(),
      );
      controller?.addListener(() => setState(() {}));
    });
  }

  @override
  void initState() {
    super.initState();
    nextCard();
  }

  @override
  Widget build(BuildContext context) {
    final controller = this.controller;
    return Scaffold(
      appBar: AppBar(title: Text(method?.data.name ?? 'Review')),
      body: SafeArea(
        child: controller != null
            ? switch (controller.step) {
                .learning => LearnPage(controller: controller),
                .reviewing => ReviewPlaceBell(controller: controller),
                .done => DonePage(controller: controller),
              }
            : Text('Loading...'),
      ),
    );
  }
}

class LearnPage extends StatelessWidget {
  const LearnPage({super.key, required this.controller});

  final ReviewController controller;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisAlignment: .spaceBetween,
      crossAxisAlignment: .center,
      spacing: 8,
      children: [
        Container(
          decoration: BoxDecoration(
            color: context.colorScheme.primaryContainer,
          ),
          padding: .all(16),
          child: Row(
            spacing: 8,
            mainAxisAlignment: .center,
            children: [
              Icon(Icons.school, color: context.colorScheme.onPrimaryContainer),
              Text(
                "New card",
                style: context.textTheme.titleMedium?.copyWith(
                  color: context.colorScheme.onPrimaryContainer,
                ),
              ),
            ],
          ),
        ),
        Flexible(
          child: Column(
            mainAxisSize: .min,
            children: [
              QuestionHeader(
                name: controller.name,
                placeBell: controller.placeBell,
              ),
              Flexible(
                child: MethodDiagram.grid(
                  method: controller.parsed,
                  focusBell: controller.placeBell,
                ),
              ),
            ],
          ),
        ),
        Container(
          alignment: .center,
          decoration: BoxDecoration(
            color: context.colorScheme.surfaceContainer,
          ),
          padding: .all(8),
          child: Column(
            mainAxisSize: .min,
            children: [
              Text("Place bell order", style: context.textTheme.titleMedium),
              PlaceBellOrder(bells: controller.parsed.placeBellOrder),
            ],
          ),
        ),
        FilledButton.tonalIcon(
          style: FilledButton.styleFrom(
            minimumSize: Size(120, 60),
            shape: RoundedRectangleBorder(borderRadius: .all(.circular(16))),
          ),
          onPressed: controller.done,
          icon: Icon(Icons.check),
          label: Text("Continue"),
        ),
        SizedBox(),
      ],
    ),
  );
}

class PracticePage extends StatefulWidget {
  PracticePage({super.key, required this.method, this.placeBell});

  final MethodData method;
  final int? placeBell;
  late final parsed = method.parse();

  @override
  State<PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends State<PracticePage> {
  late int? placeBell = widget.placeBell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.method.name)),
      body: SafeArea(
        child: ReviewPlaceBell(
          controller: PracticeController(
            data: widget.method,
            placeBell: placeBell ?? widget.parsed.insideBells[0],
            type: .blueline,
            onDone: () => context.pop(),
          ),
        ),
      ),
    );
  }
}

class ReviewPlaceBell extends StatelessWidget {
  const ReviewPlaceBell({super.key, required this.controller});

  final QuestionController controller;

  @override
  Widget build(BuildContext context) {
    return switch (controller.type) {
      .nextPlaceBell => NextPlaceBell(controller: controller),
      .blueline => DrawBlueline(controller: controller),
    };
  }
}

class QuestionHeader extends StatelessWidget {
  final String name;
  final int? placeBell;

  const QuestionHeader({
    super.key,
    required this.name,
    required this.placeBell,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .center,
    children: [
      Text(name, style: Theme.of(context).textTheme.headlineMedium),
      if (placeBell != null)
        Text(
          '${ordinalString(placeBell! + 1)} place bell',
          style: Theme.of(context).textTheme.titleMedium,
        ),
    ],
  );
}

class DrawBlueline extends StatefulWidget {
  const DrawBlueline({super.key, required this.controller});

  final QuestionController controller;

  @override
  State<StatefulWidget> createState() => _DrawBluelineState();
}

class _DrawBluelineState extends State<DrawBlueline> {
  late final Prefs prefs = context.read();
  QuestionController get controller => widget.controller;

  final FocusNode _focusNode = FocusNode();
  late final _scrollController = ScrollController();
  late final List<List<int>> rows = widget.controller.parsed.rows.toList();

  int step = 0;
  final HashSet<int> errorButtons = HashSet();

  void scrollDown() {
    if (_scrollController.hasClients &&
        _scrollController.positions.length == 1) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: .new(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void error() => controller.error();

  bool input(int direction, {bool safe = false}) {
    if (step >= rows.length - 1) {
      if (!safe) error();
      return false;
    }
    final int pos = rows[step].indexOf(controller.placeBell);
    final int next = pos + direction;
    final row = rows[step + 1];
    if (next < 0 ||
        next >= row.length ||
        row.elementAtOrNull(next) != controller.placeBell) {
      if (!safe) {
        error();
        errorButtons.add(direction);
      }
      return false;
    }

    HapticFeedback.lightImpact();
    setState(() {
      errorButtons.clear();
      step++;
    });
    if (step == rows.length - 1 && !prefs.manualFinish) {
      Future.delayed(.new(milliseconds: 250), () {
        controller.done();
      });
    }
    return true;
  }

  void longInput(int direction) {
    if (direction == 0) {
      input(0);
      return;
    }
    for (int i = 0; i < 100; i++) {
      if (!input(direction, safe: true)) break;
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget makeButton(
      int direction,
      IconData icon, {
      OutlinedBorder? border,
      BorderRadiusGeometry? radius,
      bool expand = true,
    }) {
      final bg = errorButtons.contains(direction)
          ? Colors.red
          : context.colorScheme.secondaryContainer;
      final w = Container(
        decoration: BoxDecoration(
          color: bg,
          border: .all(color: context.colorScheme.surface),
          borderRadius: radius ?? BorderRadius.circular(16),
        ),
        clipBehavior: .antiAlias,
        child: Material(
          type: .transparency,
          child: InkWell(
            onTapDown: (_) => input(direction),
            onLongPress: () => longInput(direction),
            child: Icon(icon),
          ),
        ),
      );
      return expand ? Expanded(child: w) : w;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => scrollDown());
    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (e) {
        if (e is! KeyDownEvent) return;
        switch (e.logicalKey) {
          case .arrowLeft:
            input(-1);
          case .arrowDown:
            input(0);
          case .arrowRight:
            input(1);
        }
      },
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Expanded(
            child: Stack(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) => ListView(
                    padding: .only(
                      bottom: 64,
                      top: max(constraints.maxHeight - 250, 0),
                    ),
                    controller: _scrollController,
                    children: [
                      Column(
                        crossAxisAlignment: .center,
                        children: [
                          QuestionHeader(
                            name: controller.name,
                            placeBell: controller.placeBell,
                          ),
                          MethodDiagram.review(
                            method: controller.parsed,
                            placeBell: controller.placeBell,
                            step: step,
                            drawLeadEnds: !prefs.manualFinish,
                            hideTreble: prefs.hideTreble,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  alignment: .topLeft,
                  padding: .all(8),
                  child: Card(
                    child: Padding(
                      padding: .all(8),
                      child: Text(
                        "Errors: ${controller.errors}",
                        style: context.textTheme.titleMedium?.copyWith(
                          color: controller.errors > 0
                              ? Colors.red
                              : Colors.green,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: .all(8),
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                SizedBox(
                  height: 128,
                  child: Row(
                    crossAxisAlignment: .stretch,
                    children: [
                      makeButton(
                        -1,
                        Icons.keyboard_arrow_left_rounded,
                        radius: .only(topLeft: .circular(16)),
                      ),
                      makeButton(
                        1,
                        Icons.keyboard_arrow_right_rounded,
                        radius: .only(topRight: .circular(16)),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 128,
                  child: makeButton(
                    0,
                    Icons.keyboard_arrow_down_rounded,
                    radius: .vertical(bottom: .circular(16)),
                    expand: false,
                  ),
                ),
                if (prefs.manualFinish)
                  SizedBox(
                    height: 128,
                    child: Padding(
                      padding: .only(top: 16),
                      child: OutlinedButton(
                        style: .new(
                          shape: .all(
                            RoundedRectangleBorder(borderRadius: .circular(16)),
                          ),
                        ),
                        onPressed: () {
                          if (step == rows.length - 1) {
                            controller.done();
                          } else {
                            error();
                          }
                        },
                        child: Text('Done'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class NextPlaceBell extends StatefulWidget {
  const NextPlaceBell({super.key, required this.controller});

  final QuestionController controller;

  @override
  State<StatefulWidget> createState() => NextPlaceBellState();
}

class NextPlaceBellState extends State<NextPlaceBell> {
  QuestionController get controller => widget.controller;
  ParsedMethod get method => widget.controller.parsed;
  Set<int> errorButtons = {};

  void onInput(int n) {
    HapticFeedback.lightImpact();
    if (n == method.nextPlaceBell(controller.placeBell)) {
      controller.done();
    } else {
      controller.error();
      setState(() {
        errorButtons.add(n);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: .all(16),
      child: Column(
        crossAxisAlignment: .center,
        mainAxisAlignment: .end,
        spacing: 8,
        children: [
          QuestionHeader(
            name: controller.name,
            placeBell: controller.placeBell,
          ),
          Text("Which place bell is next?"),
          PlaceBellOrder(bells: [controller.placeBell, null]),
          SizedBox(height: 32),
          for (int i = 0; i < 4 || i * 3 < method.stage; i++)
            Row(
              spacing: 8,
              mainAxisAlignment: .center,
              children: [
                for (int n = (i * 3); n < (i * 3) + 3; n++)
                  () {
                    final enabled =
                        n != controller.placeBell &&
                        method.insideBells.contains(n);
                    final isError = errorButtons.contains(n);
                    final bg = enabled
                        ? isError
                              ? Colors.red
                              : MethodPainter.color(n, bg: true)
                        : context.colorScheme.surfaceContainer;
                    final textStyle = context.textTheme.headlineLarge?.copyWith(
                      fontWeight: .bold,
                      color: enabled
                          ? isError
                                ? Colors.white
                                : MethodPainter.color(n)
                          : Colors.grey.shade800,
                    );
                    final text = n < method.stage ? "${n + 1}" : "";
                    return SizedBox.square(
                      dimension: 80,
                      child: Material(
                        color: bg,
                        borderRadius: .circular(8),
                        clipBehavior: .antiAlias,
                        child: InkWell(
                          onTap: enabled ? () => onInput(n) : null,
                          child: Center(child: Text(text, style: textStyle)),
                        ),
                      ),
                    );
                  }(),
              ],
            ),
        ],
      ),
    );
  }
}

class PlaceBellOrder extends StatelessWidget {
  const PlaceBellOrder({super.key, required this.bells});

  final List<int?> bells;

  @override
  Widget build(BuildContext context) => DefaultTextStyle(
    style: context.textTheme.headlineMedium!.copyWith(fontWeight: .bold),
    child: Wrap(
      crossAxisAlignment: .center,
      spacing: bells.length > 8 ? 4 : 8,
      runSpacing: 8,
      children: <Widget>[
        for (final n in bells)
          n != null
              ? Text("${n + 1}", style: .new(color: MethodPainter.color(n)))
              : Text("?", style: .new(color: Colors.grey)),
      ].intersperse(const Icon(Icons.arrow_forward_rounded, fontWeight: .bold)),
    ),
  );
}

class DonePage extends StatelessWidget {
  const DonePage({super.key, required this.controller});

  final ReviewController controller;

  Widget methodViewPage(BuildContext context) => MethodViewPage(
    method: controller.method,
    initialPlaceBell: controller.placeBell,
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: .symmetric(vertical: 8),
      child: Column(
        spacing: 8,
        mainAxisAlignment: .spaceBetween,
        children: [
          QuestionHeader(
            name: controller.name,
            placeBell: controller.placeBell,
          ),
          Flexible(
            child: GestureDetector(
              onTap: () => context.push(methodViewPage),
              child: MethodDiagram.grid(
                method: controller.method.parse(),
                focusBell: controller.placeBell,
              ),
            ),
          ),
          Divider(indent: 32, endIndent: 32),
          Center(
            child: Text(
              controller.errors == 0
                  ? "Perfect"
                  : "${controller.errors} errors",
              style: context.textTheme.displayMedium?.copyWith(
                color: controller.errors == 0 ? Colors.green : Colors.red,
              ),
            ),
          ),
          Divider(indent: 32, endIndent: 32),
          Row(
            mainAxisAlignment: .spaceEvenly,
            children: [
              TextButton.icon(
                style: TextButton.styleFrom(
                  minimumSize: Size(120, 60),
                  shape: RoundedRectangleBorder(
                    borderRadius: .all(.circular(16)),
                  ),
                ),
                onPressed: () => context.push(methodViewPage),
                label: Text("View method"),
                icon: Icon(Icons.open_in_new),
              ),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  minimumSize: Size(120, 60),
                  shape: RoundedRectangleBorder(
                    borderRadius: .all(.circular(16)),
                  ),
                ),
                onPressed: () => controller.saveReview(),
                icon: Icon(Icons.check),
                label: Text('Save and continue'),
              ),
            ],
          ),
          SizedBox(),
          Container(
            alignment: .center,
            child: SegmentedButton<fsrs.Rating>(
              expandedInsets: EdgeInsets.symmetric(horizontal: 8),
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.standard,
                selectedForegroundColor: Colors.black,
                selectedBackgroundColor: switch (controller.rating) {
                  .again => Colors.red.shade400,
                  .hard => Colors.amber,
                  .good => Colors.green,
                  .easy => Colors.blue.shade400,
                },
                shape: RoundedRectangleBorder(
                  borderRadius: .all(.circular(15)),
                ),
              ),
              selected: .of([controller.rating]),
              onSelectionChanged: (s) {
                controller.rating = s.first;
              },
              showSelectedIcon: false,
              segments: fsrs.Rating.values
                  .map(
                    (r) => ButtonSegment(
                      value: r,
                      icon: Icon(switch (r) {
                        .again => Icons.replay_rounded,
                        .hard => Icons.warning_amber_rounded,
                        .good => Icons.thumb_up_rounded,
                        .easy => Icons.emoji_emotions_rounded,
                      }),
                      label: Column(
                        children: [
                          Text(r.name.capitalize(), softWrap: false),
                          Text(
                            (() {
                              final t = controller.reviewed.elementAtOrNull(
                                r.index,
                              );
                              if (t == null) {
                                return '-';
                              }
                              final (:card, :reviewLog) = t;
                              final time = card.due.difference(
                                reviewLog.reviewDateTime,
                              );
                              return time.format();
                            })(),
                            softWrap: false,
                            style: TextStyle(
                              fontWeight: .normal,
                              fontSize: context.textTheme.bodySmall?.fontSize,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

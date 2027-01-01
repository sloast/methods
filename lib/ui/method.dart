import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/method.dart';
import '../core/model.dart';
import '../db/repo.dart';
import '../util/util.dart';

import 'diagram.dart';
import 'edit.dart';
import 'review.dart';
import 'util.dart';

class MethodViewPage extends StatefulWidget {
  MethodViewPage({
    super.key,
    required Method method,
    this.initialTab,
    this.initialPlaceBell,
  }) : method = method,
       methodData = method.data;

  const MethodViewPage.library({
    super.key,
    required this.methodData,
    this.initialTab,
    this.initialPlaceBell,
  }) : method = null;

  final Method? method;
  final MethodData methodData;
  final MethodViewerTab? initialTab;
  final int? initialPlaceBell;

  @override
  State<MethodViewPage> createState() => _MethodViewPageState();
}

class _MethodViewPageState extends State<MethodViewPage> {
  late final Repository repo = context.read();
  AnimationStatus _menuStatus = .dismissed;

  Stream<(Method?, List<MethodCard>)>? stream;

  void refreshStream() {
    if (widget.methodData.libraryId != null) {
      stream = repo.watchDeck(widget.methodData.libraryId!, library: true);
    } else if (widget.method != null) {
      stream = repo.watchDeck(widget.method!.id, library: false);
    }
  }

  @override
  void initState() {
    super.initState();
    refreshStream();
  }

  @override
  void didUpdateWidget(covariant MethodViewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    refreshStream();
  }

  Widget menu(BuildContext context) {
    return MenuAnchor(
      animated: true,
      onAnimationStatusChanged: (s) => _menuStatus = s,
      menuChildren: [
        MenuItemButton(
          leadingIcon: Icon(Icons.rocket_launch_rounded),
          child: Text('Practice'),
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (ctx) => PracticePage(method: widget.methodData),
              ),
            );
          },
        ),

        if (widget.methodData.libraryId == null && widget.method != null)
          MenuItemButton(
            leadingIcon: Icon(Icons.edit),
            child: Text('Edit'),
            onPressed: () async {
              final r = await context.push(
                (_) => EditPage(method: widget.method!),
              );
              if (r == true && context.mounted) context.pop();
            },
          ),
      ],
      builder: (context, controller, child) => IconButton(
        onPressed: () {
          if (_menuStatus.isForwardOrCompleted) {
            controller.close();
          } else {
            controller.open();
          }
        },
        icon: Icon(Icons.more_vert),
      ),
    );
  }

  Widget builder(
    BuildContext context,
    AsyncSnapshot<(Method?, List<MethodCard>)> snap,
  ) {
    if (snap.hasError) {
      error(context, snap.error);
    }

    final (method, List<MethodCard> cards) =
        snap.data ?? (widget.method, const []);

    return MethodViewer(
      methodData: method?.data ?? widget.methodData,
      method: method,
      cards: cards,
      initialTab: widget.initialTab ?? MethodViewer._defaultInitialTab,
      initialPlaceBell: widget.initialPlaceBell,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.methodData.name),
        actions: [menu(context)],
        actionsPadding: .only(right: 8),
      ),
      body: StreamBuilder(stream: stream, builder: builder),
    );
  }
}

class MethodViewer extends StatefulWidget {
  MethodViewer({
    super.key,
    required this.methodData,
    this.method,
    this.cards = const [],
    this.initialTab = _defaultInitialTab,
    this.initialPlaceBell,
  });

  static const MethodViewerTab _defaultInitialTab = .grid;

  final MethodData methodData;
  final Method? method;
  final List<MethodCard> cards;
  late final ParsedMethod parsedMethod = parsePlaceNotation(
    methodData.placeNotation,
  );
  final MethodViewerTab initialTab;
  final int? initialPlaceBell;

  @override
  State<StatefulWidget> createState() => MethodViewerState();
}

enum MethodViewerTab { info, grid, line, deck }

class MethodViewerState extends State<MethodViewer>
    with SingleTickerProviderStateMixin {
  static const List<Tab> tabs = [
    Tab(text: "Info"),
    Tab(text: "Grid"),
    Tab(text: "Line"),
    Tab(text: "Deck"),
  ];

  late final Repository repo = context.read();
  final fsrs.Scheduler scheduler = fsrs.Scheduler();

  late TabController _tabController;

  int? focusBell;

  @override
  void initState() {
    super.initState();
    focusBell = widget.initialPlaceBell;
    _tabController = TabController(
      vsync: this,
      length: tabs.length,
      initialIndex: widget.initialTab.index,
      animationDuration: Duration(milliseconds: 300),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget deckTab() {
      if (widget.method?.hasDeck != true) {
        return Column(
          mainAxisAlignment: .center,
          spacing: 8,
          children: [
            Text("You haven't created a deck for this method."),
            FilledButton.tonalIcon(
              onPressed: () {
                repo.createDeck(widget.methodData, methodId: widget.method?.id);
              },
              icon: Icon(Icons.add_rounded),
              label: Text("Create deck"),
            ),
          ],
        );
      }
      return Column(
        crossAxisAlignment: .start,
        children: [
          Row(
            mainAxisAlignment: .spaceBetween,
            children: [
              const Header(text: "Cards", padding: .only(left: 20, top: 16)),
              Container(
                padding: .only(right: 16, top: 16),
                alignment: .center,
                child: FilledButton.tonalIcon(
                  icon: Icon(Icons.delete_forever_rounded),
                  label: Text('Delete deck'),
                  onPressed: () async {
                    try {
                      bool confirmed = await yesNoDialog(
                        context,
                        'Delete deck?',
                        Text(
                          'This will permanently delete all associated cards.',
                        ),
                      );
                      if (confirmed) {
                        await repo.deleteDeck(widget.method!.id);
                      }
                    } catch (e) {
                      if (context.mounted) error(context, e);
                    }
                  },
                ),
              ),
            ],
          ),
          Expanded(
            child: Padding(
              padding: .all(16),
              child: TileGroup(
                scrollable: true,
                children: [
                  for (final c in widget.cards)
                    CardEntry(card: c, repo: repo, scheduler: scheduler),
                ],
              ),
            ),
          ),
        ],
      );
    }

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
          child: TabBarView(
            controller: _tabController,
            physics: CustomPageViewScrollPhysics(),
            children: [
              InfoPanel(method: widget.method, methodData: widget.methodData),
              Container(
                alignment: .topCenter,
                child: MethodDiagram.grid(
                  method: widget.parsedMethod,
                  focusBell: focusBell,
                ),
              ),
              ScalableDiagram(
                method: widget.parsedMethod,
                focusBell: focusBell,
              ),
              deckTab(),
            ],
          ),
        ),
        ListenableBuilder(
          listenable: _tabController.animation!,
          builder: (context, child) {
            final page = _tabController.animation!.value;
            final val = clampDouble(min(page, 3 - page), 0, 1);
            return ClipRect(
              child: Align(
                alignment: .topCenter,
                heightFactor: val,
                child: child!,
              ),
            );
          },
          child: Row(
            children: [
              for (final n in widget.parsedMethod.insideBells)
                FocusButton(
                  n: n,
                  selected: focusBell == n,
                  onclick: () {
                    setState(() {
                      focusBell = focusBell == n ? null : n;
                    });
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class InfoPanel extends StatelessWidget {
  InfoPanel({super.key, required this.method, required this.methodData})
    : parsed = methodData.parse();

  final Method? method;
  final MethodData methodData;
  final ParsedMethod parsed;

  late final int courseLength = parsed.plainCourse.length - 1;

  @override
  Widget build(BuildContext context) {
    Widget entry(
      String label,
      Object? value, {
      bool copy = false,
      String? copyText,
      void Function()? onTap,
      Widget? trailingIcon,
    }) => ListTile(
      title: Text(label),
      minTileHeight: 0,
      shape: RoundedRectangleBorder(borderRadius: .circular(4)),
      onTap: copy
          ? () async {
              final text = copyText ?? value.toString();
              await Clipboard.setData(ClipboardData(text: text));
              if (context.mounted) {
                snackbar(context, 'Copied "$text"');
              }
            }
          : onTap,
      subtitle: Text(value.toString()),
      titleTextStyle: context.textTheme.labelLarge?.copyWith(
        color: context.colorScheme.onSurfaceVariant,
      ),
      subtitleTextStyle: context.textTheme.bodyLarge?.copyWith(
        color: context.colorScheme.onSurface,
      ),
      trailing: trailingIcon ?? (copy ? Icon(Icons.copy_rounded) : null),
    );

    Widget row(List<Widget> children) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: .stretch,
        children: children
            .map<Widget>((e) => Expanded(child: e))
            .intersperse(
              const VerticalDivider(width: 1, indent: 8, endIndent: 8),
            ),
      ),
    );

    return ListView(
      padding: .symmetric(horizontal: 16),
      children: [
        Column(
          crossAxisAlignment: .start,
          spacing: 8,
          children: [
            Header(text: "Basic info"),
            TileGroup(
              children: [
                entry("Name", methodData.name, copy: true),
                entry("Place notation", methodData.placeNotation, copy: true),
                entry(
                  "Stage",
                  "${methodData.stage} (${stageName(methodData.stage)})",
                ),
                if (methodData.libraryId != null)
                  entry(
                    "Complib ID",
                    methodData.libraryId,
                    onTap: () {
                      final url = Uri.parse(
                        "https://complib.org/method/${methodData.libraryId!}",
                      );
                      launchUrl(url);
                    },
                    trailingIcon: Icon(Icons.open_in_new_rounded),
                  ),
              ],
            ),
            Header(text: "Details"),
            TileGroup(
              children: [
                entry("Place bell order", toRowString(parsed.placeBellOrder)),
                entry("Lead end", toRowString(parsed.leadEnd ?? [])),
              ],
            ),
            Header(text: "Stats"),
            TileGroup(
              children: [
                row([
                  entry("Lead", "${parsed.length} rows"),
                  entry(
                    "Course",
                    "$courseLength rows / ${courseLength ~/ parsed.length} leads",
                  ),
                ]),
                row([
                  entry("Hunt bells", "${parsed.huntBells.length}"),
                  entry("Working bells", "${parsed.insideBells.length}"),
                ]),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class CardEntry extends StatelessWidget {
  const CardEntry({
    super.key,
    required this.card,
    required this.repo,
    required this.scheduler,
  });

  final MethodCard card;
  final Repository repo;
  final fsrs.Scheduler scheduler;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    title: Text(switch (card.type) {
      .placeBell => '${ordinalString(card.placeBell + 1)} place bell',
    }),
    subtitle: Row(
      spacing: 8,
      children: card.learned
          ? [
              Text(
                'D: ${card.card.difficulty?.toStringAsFixed(2)}',
                style: .new(
                  color: card.card.difficulty.map((c) => colormap(1 - c / 10)),
                ),
              ),
              Text(
                'S: ${card.card.stability?.toStringAsFixed(2)}',
                style: .new(
                  color: card.card.stability.map((c) => colormap(log(c) / 8)),
                ),
              ),
              Text(
                'R: ${scheduler.getCardRetrievability(card.card, currentDateTime: DateTime.now().add(.new(days: 365))).toStringAsFixed(2)}',
                style: .new(
                  color: card.card.stability.map((c) => colormap(log(c) / 8)),
                ),
              ),
              Text('due: ${card.card.due.difference(.now()).format(bi: true)}'),
            ]
          : [Text("Not yet learned")],
    ),
    value: !card.paused,
    onChanged: (value) async {
      await repo.updateCard(card.id, paused: !value);
    },
  );
}

class FocusButton extends StatelessWidget {
  const FocusButton({
    super.key,
    required this.n,
    required this.selected,
    required this.onclick,
  });

  final int n;
  final bool selected;
  final void Function() onclick;

  @override
  Widget build(BuildContext context) {
    final bgColor = MethodPainter.color(n, bg: !selected);
    return Expanded(
      child: Material(
        color: bgColor,
        child: InkWell(
          onTap: onclick,
          child: SafeArea(
            child: Container(
              alignment: .center,
              height: 64,
              child: Text(
                placeBellChars[n],
                style: context.textTheme.headlineLarge?.copyWith(
                  fontWeight: .bold,
                  color: selected
                      ? textColourOn(bgColor)
                      : MethodPainter.color(n),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ScalableDiagram extends StatefulWidget {
  const ScalableDiagram({
    super.key,
    required this.method,
    required this.focusBell,
  });

  final ParsedMethod method;
  final int? focusBell;

  @override
  State<StatefulWidget> createState() => ScalableDiagramState();
}

class ScalableDiagramState extends State<ScalableDiagram>
    with AutomaticKeepAliveClientMixin {
  double scale = 1;
  double scaleOffset = 1;

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return GestureDetector(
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
      child: ListView(
        padding: .all(16),
        children: [
          Container(
            alignment: .topCenter,
            child: MethodDiagram.line(
              method: widget.method,
              focusBell: widget.focusBell,
              scale: scale,
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}

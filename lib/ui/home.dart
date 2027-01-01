import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:provider/provider.dart';

import '../core/library.dart';
import '../core/model.dart';
import '../core/prefs.dart';
import '../db/json.dart';
import '../db/repo.dart';
import '../util/util.dart';

import 'edit.dart';
import 'method.dart';
import 'review.dart';
import 'util.dart';

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

enum HomePageTab {
  decks(
    NavigationDestination(
      label: 'Decks',
      icon: Icon(Icons.library_books_outlined),
      selectedIcon: Icon(Icons.library_books),
    ),
  ),
  methods(
    NavigationDestination(label: 'Methods', icon: Icon(Icons.search_rounded)),
  ),
  options(
    NavigationDestination(
      label: 'Options',
      icon: Icon(Icons.settings_outlined),
      selectedIcon: Icon(Icons.settings),
    ),
  );

  const HomePageTab(this.dest);

  final NavigationDestination dest;
}

class _MyHomePageState extends State<MyHomePage> with WidgetsBindingObserver {
  final scaffoldKey = GlobalKey<ScaffoldState>();
  late final Repository repo = context.read();
  late final Prefs prefs = context.read();
  late final MethodLibrary methodLibrary = context.read();

  final searchController = TextEditingController();
  final _pageController = PageController();
  String? searchQuery;
  late Future<List<DeckWithCounts>> decks;
  late List<MethodData> libraryMethods = methodLibrary.search("");

  HomePageTab currentTab = .decks;

  void reload([dynamic _]) {
    setState(() {
      decks = repo.listDecksAndDueCount();
    });
  }

  void goto(HomePageTab tab) => gotoIndex(tab.index);

  void gotoIndex(int index) {
    _pageController.jumpToPage(index);
  }

  void runSearch([String? query]) {
    final q = (searchQuery = query ?? searchQuery ?? '').toLowerCase();
    setState(() {
      libraryMethods = methodLibrary.search(q);
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    reload();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reload();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == .resumed) reload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    searchController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget stageIcon(int stage, {Widget? child}) => DecoratedBox(
      decoration: BoxDecoration(
        color: switch (stage) {
          4 => Colors.pink.shade200,
          5 => Colors.purple,
          6 => Colors.indigoAccent,
          7 => Colors.cyan,
          8 => Colors.green.shade600,
          9 => Colors.lightGreen.shade300,
          10 => Colors.yellow,
          11 => Colors.orange,
          12 => Colors.red,
          _ => Colors.grey,
        },
        borderRadius: .circular(8),
      ),
      child: SizedBox.square(
        dimension: 32,
        child: Center(
          child:
              child ??
              Text(
                '$stage',
                textAlign: .center,
                style: .new(
                  fontSize: 18,
                  fontWeight: .w900,
                  color: Colors.black,
                ),
              ),
        ),
      ),
    );

    // Decks
    final decksPage = FutureBuilder(
      future: decks,
      builder: (ctx, snapshot) {
        if (snapshot.hasError) error(ctx, 'Error: ${snapshot.error}');
        if (snapshot.data?.isEmpty == true) {
          return Center(
            child: Column(
              mainAxisAlignment: .center,
              spacing: 8,
              children: [
                Text(
                  "You don't have any decks.\nGo to Methods and press the + next to a method to start learning.",
                  textAlign: .center,
                ),
                FilledButton.icon(
                  onPressed: () => goto(.methods),
                  icon: Icon(Icons.search_rounded),
                  label: Text("Go to Methods"),
                ),
              ],
            ),
          );
        }
        Widget elem(DeckWithCounts d) {
          final m = d.method;
          return ListTile(
            leading: stageIcon(m.data.stage),
            title: Text(m.data.name),
            subtitle: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: "${d.toReview} to review${d.toLearn > 0 ? ',' : ''}",
                    style: .new(
                      color: switch (d.toReview) {
                        0 => Colors.grey,
                        _ => Colors.greenAccent,
                      },
                    ),
                  ),
                  if (d.toLearn > 0)
                    TextSpan(
                      text: " ${d.toLearn} to learn",
                      style: .new(color: Colors.cyanAccent),
                    ),
                ],
              ),
            ),
            onTap: () =>
                context.push((_) => MethodViewPage(method: m)).then(reload),
            trailing: IconButton(
              icon: Icon(Icons.settings),
              onPressed: () => context
                  .push((_) => MethodViewPage(method: m, initialTab: .deck))
                  .then(reload),
            ),
          );
        }

        return ListView(
          padding: .all(16),
          children: [
            TileGroup(children: snapshot.data?.map(elem).toList() ?? []),
          ],
        );
      },
    );

    Widget methodTile(BuildContext context, int i) {
      final m = libraryMethods[i];
      return GroupedTile(
        index: i,
        length: libraryMethods.length,
        padding: .only(bottom: 2),
        child: ListTile(
          leading: stageIcon(m.stage),
          title: Text(m.name, maxLines: 1),
          onTap: () async => context
              .push((ctx) => MethodViewPage.library(methodData: m))
              .then(reload),
          trailing: IconButton(
            onPressed: () async {
              await repo.createDeck(m);
              if (context.mounted) {
                snackbar(context, "Created deck for ${m.name}");
              }
              reload();
            },
            icon: Icon(Icons.add_rounded),
          ),
        ),
      );
    }

    // Methods
    final methodsPage = ListView.builder(
      padding: .all(8),
      itemCount: libraryMethods.length,
      itemBuilder: methodTile,
      prototypeItem: methodTile(context, 0),
    );

    // Settings
    Widget header(String text) => Container(
      padding: .only(left: 16, top: 16),
      child: Text(
        text,
        style: context.textTheme.titleMedium?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
        textAlign: .start,
      ),
    );

    Widget actionButton({
      required IconData icon,
      required String label,
      required void Function()? onPressed,
    }) => FilledButton.tonalIcon(
      icon: Icon(icon),
      label: Text(label),
      onPressed: onPressed,
    );

    final settingsPage = Column(
      crossAxisAlignment: .stretch,
      children: [
        header("Reviewing"),
        SwitchListTile(
          title: Text("Hide treble line"),
          subtitle: Text("Treble line will only be shown when nearby"),
          value: prefs.hideTreble,
          onChanged: (v) => setState(() => prefs.hideTreble = v),
        ),
        SwitchListTile(
          title: Text("Manually finish reviews"),
          subtitle: Text('Tests that you know where each place bell ends'),
          value: prefs.manualFinish,
          onChanged: (v) => setState(() => prefs.manualFinish = v),
        ),
        SwitchListTile(
          title: Text("Test place bell order"),
          subtitle: Text('Asks what the next place bell is before each review'),
          value: prefs.testOrder,
          onChanged: (v) => setState(() => prefs.testOrder = v),
        ),

        // Actions
        header("Actions"),
        Container(
          padding: .all(16),
          child: Wrap(
            alignment: .start,
            spacing: 16,
            runSpacing: 16,
            children: [
              actionButton(
                icon: Icons.download,
                label: "Import",
                onPressed: () async {
                  try {
                    final file = await FilePicker.pickFile(
                      dialogTitle: "Import methods.json...",
                    );
                    if (file == null) return;
                    await repo.udb.importJson(
                      await utf8.decodeStream(file.readAsByteStream()),
                    );
                  } catch (e) {
                    if (!context.mounted) return;
                    error(context, e);
                  }
                },
              ),
              actionButton(
                icon: Icons.upload,
                label: "Export",
                onPressed: () async {
                  try {
                    await FilePicker.saveFile(
                      fileName: 'methods.json',
                      bytes: utf8.encode(await repo.udb.exportJson()),
                    );
                  } catch (e) {
                    if (!context.mounted) return;
                    error(context, e);
                  }
                },
              ),
              actionButton(
                icon: Icons.delete_forever,
                label: "Delete all data",
                onPressed: () async {
                  if (await yesNoDialog(
                    context,
                    "Reset Database?",
                    Text("This will delete all of your saved progress."),
                  )) {
                    repo.udb.reset();
                  }
                },
              ),
              if (kDebugMode)
                actionButton(
                  icon: Icons.add,
                  label: "Add custom method",
                  onPressed: () {
                    Navigator.of(context)
                        .push(MaterialPageRoute(builder: (ctx) => EditPage()))
                        .then((b) {
                          if (b == true) reload();
                        });
                  },
                ),
            ],
          ),
        ),
      ],
    );

    return Scaffold(
      key: scaffoldKey,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: currentTab == .methods
            ? TextField(
                controller: searchController,
                enableSuggestions: false,
                autofocus: true,
                decoration: .new(
                  hint: Text('Search methods'),
                  suffixIcon: IconButton(
                    onPressed: () {
                      searchController.clear();
                      runSearch('');
                    },
                    icon: Icon(Icons.clear),
                  ),
                ),
                onChanged: runSearch,
              )
            : Text(currentTab.dest.label),
      ),
      body: PageView(
        controller: _pageController,
        physics: CustomPageViewScrollPhysics(),
        children: [
          for (final t in HomePageTab.values)
            switch (t) {
              .decks => decksPage,
              .methods => methodsPage,
              .options => settingsPage,
            },
        ],
        onPageChanged: (inx) {
          currentTab = HomePageTab.values[inx];
          reload();
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => (context.push((ctx) => ReviewPage()).then(reload),),
        tooltip: 'Study',
        label: Text('Study'),
        icon: const Icon(Symbols.cards_stack),
      ),

      drawer: NavigationDrawer(
        onDestinationSelected: gotoIndex,
        selectedIndex: currentTab.index,
        children: [
          CloseButton(onPressed: () => Navigator.of(context).pop()),
          for (final t in HomePageTab.values)
            NavigationDrawerDestination(
              label: Text(t.dest.label),
              icon: t.dest.icon,
              selectedIcon: t.dest.selectedIcon,
            ),
        ],
      ),

      bottomNavigationBar: NavigationBar(
        onDestinationSelected: gotoIndex,
        selectedIndex: currentTab.index,
        destinations: [for (final t in HomePageTab.values) t.dest],
      ),
    );
  }
}

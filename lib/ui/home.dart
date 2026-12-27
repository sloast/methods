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

import 'deck.dart';
import 'edit.dart';
import 'method.dart';
import 'review.dart';

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> with WidgetsBindingObserver {
  final scaffoldKey = GlobalKey<ScaffoldState>();
  static const List<NavigationDestination> destinations =
      <NavigationDestination>[
        NavigationDestination(
          label: 'Decks',
          icon: Icon(Icons.library_books_outlined),
          selectedIcon: Icon(Icons.library_books),
        ),
        NavigationDestination(
          label: 'Methods',
          icon: Icon(Icons.search_rounded),
        ),
        NavigationDestination(
          label: 'Options',
          icon: Icon(Icons.settings_outlined),
          selectedIcon: Icon(Icons.settings),
        ),
      ];

  late final Repository repo = context.read();
  late final Prefs prefs = context.read();
  late final MethodLibrary methodLibrary = context.read();

  final searchController = TextEditingController();
  String? searchQuery;
  late Future<List<(Method, int)>> decks;
  late List<MethodData> libraryMethods;

  int currentPageIndex = 0;

  void reload([dynamic _]) {
    decks = repo.listDecksAndDueCount();
    runSearch();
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
    final decksPage = list(
      decks,
      t2<Method, int, Widget>(
        (m, i) => Card(
          child: ListTile(
            leading: stageIcon(m.data.stage),
            title: Text(m.data.name),
            subtitle: Text(
              "$i to review",
              style: .new(
                color: switch (i) {
                  0 => Colors.grey,
                  _ => Colors.greenAccent,
                },
              ),
            ),
            onTap: () async {
              if (context.mounted) {
                context.push((_) => MethodViewPage(method: m));
              }
            },
            trailing: IconButton(
              icon: Icon(Icons.settings),
              onPressed: () =>
                  context.push((_) => DeckViewPage(method: m)).then(reload),
            ),
          ),
        ),
      ),
      ifEmpty: () => Center(
        child: Text(
          "You don't have any decks.\nGo to Methods and press the + next to a method to start learning.",
          textAlign: .center,
        ),
      ),
    );

    // Methods
    final methodsPage = ListView.builder(
      padding: .all(8),
      itemCount: libraryMethods.length,
      itemBuilder: (context, i) {
        final m = libraryMethods[i];
        return Card(
          child: ListTile(
            leading: stageIcon(m.stage),
            title: Text(m.name),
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
      },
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
        title: currentPageIndex == 1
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
            : Text(destinations[currentPageIndex].label),
      ),
      body: SafeArea(
        child: [decksPage, methodsPage, settingsPage][currentPageIndex],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => (context.push((ctx) => ReviewPage()).then(reload),),
        tooltip: 'Study',
        label: Text('Study'),
        icon: const Icon(Symbols.cards_stack),
      ),

      drawer: NavigationDrawer(
        onDestinationSelected: (int index) {
          setState(() {
            currentPageIndex = index;
          });
        },
        selectedIndex: currentPageIndex,
        children: [
          CloseButton(onPressed: () => Navigator.of(context).pop()),
          ...destinations.map(
            (d) => NavigationDrawerDestination(
              label: Text(d.label),
              icon: d.icon,
              selectedIcon: d.selectedIcon,
            ),
          ),
        ],
      ),

      bottomNavigationBar: NavigationBar(
        onDestinationSelected: (int index) {
          setState(() {
            currentPageIndex = index;
          });
          reload();
        },
        selectedIndex: currentPageIndex,
        destinations: destinations,
      ),
    );
  }
}

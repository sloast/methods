import 'package:flutter/material.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:provider/provider.dart';

import '../core/library.dart';
import '../core/model.dart';
import '../core/prefs.dart';
import '../db/repo.dart';
import '../util/util.dart';

import 'method.dart';
import 'review.dart';
import 'search.dart';
import 'settings.dart';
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

  Widget decksPage() => FutureBuilder(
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
                icon: const Icon(Icons.search_rounded),
                label: Text("Go to Methods"),
              ),
            ],
          ),
        );
      }

      return DecksList(decks: snapshot.data ?? [], goto: goto, reload: reload);
    },
  );

  Widget searchBar() => TextField(
    controller: searchController,
    enableSuggestions: false,
    autofocus: true,
    decoration: .new(
      hint: const Text('Search methods'),
      suffixIcon: IconButton(
        onPressed: () {
          searchController.clear();
          runSearch('');
        },
        icon: const Icon(Icons.clear),
      ),
    ),
    onChanged: runSearch,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    key: scaffoldKey,
    appBar: AppBar(
      backgroundColor: context.colorScheme.inversePrimary,
      title: currentTab == .methods ? searchBar() : Text(currentTab.dest.label),
    ),
    body: PageView(
      controller: _pageController,
      physics: CustomPageViewScrollPhysics(),
      children: [
        for (final t in HomePageTab.values)
          switch (t) {
            .decks => decksPage(),
            .methods => MethodList(
              libraryMethods: libraryMethods,
              repo: repo,
              reload: reload,
            ),
            .options => SettingsPage(reload: reload),
          },
      ],
      onPageChanged: (inx) {
        currentTab = HomePageTab.values[inx];
        reload();
      },
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => context.push((_) => ReviewPage()).then(reload),
      tooltip: 'Study',
      label: Text('Study'),
      icon: const Icon(Symbols.cards_stack),
    ),

    drawer: NavigationDrawer(
      onDestinationSelected: gotoIndex,
      selectedIndex: currentTab.index,
      children: [
        CloseButton(onPressed: () => context.pop()),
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

class DecksList extends StatelessWidget {
  const DecksList({
    super.key,
    required this.decks,
    required this.goto,
    required this.reload,
  });

  final List<DeckWithCounts> decks;
  final void Function(HomePageTab) goto;
  final void Function([dynamic]) reload;

  Widget row(BuildContext context, DeckWithCounts d) {
    final m = d.method;
    return ListTile(
      leading: StageIcon(m.data.stage),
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
      onTap: () => context.push((_) => MethodViewPage(method: m)).then(reload),
      trailing: IconButton(
        icon: const Icon(Icons.settings),
        onPressed: () => context
            .push((_) => MethodViewPage(method: m, initialTab: .deck))
            .then(reload),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: .all(16),
      children: [
        TileGroup(children: [for (final d in decks) row(context, d)]),
      ],
    );
  }
}

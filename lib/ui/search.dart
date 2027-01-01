import 'package:flutter/material.dart';
import 'package:methods/core/model.dart';
import 'package:methods/db/repo.dart';

import '../util/util.dart';

import 'method.dart';
import 'util.dart';

class MethodList extends StatelessWidget {
  const MethodList({
    super.key,
    required this.libraryMethods,
    required this.repo,
    required this.reload,
  });

  final List<MethodData> libraryMethods;
  final Repository repo;
  final void Function([dynamic]) reload;

  Widget methodTile(BuildContext context, int i) {
    final m = libraryMethods[i];
    return GroupedTile(
      index: i,
      length: libraryMethods.length,
      padding: .only(bottom: 2),
      child: ListTile(
        leading: StageIcon(m.stage),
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
          icon: const Icon(Icons.add_rounded),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: .all(8),
      itemCount: libraryMethods.length,
      itemBuilder: methodTile,
      prototypeItem: methodTile(context, 0),
    );
  }
}

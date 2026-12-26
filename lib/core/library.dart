import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:fuzzywuzzy/fuzzywuzzy.dart' as fuzzy;
import 'package:methods/core/model.dart';

class MethodLibrary {
  const MethodLibrary({required this.methods});

  final List<MethodData> methods;

  static Future<MethodLibrary> load() async {
    final List<MethodData> methods = [];

    final string = await rootBundle.loadString(
      "assets/method_library.tsv",
      cache: false,
    );
    for (final line in string.split("\n")) {
      if (line.isEmpty) continue;
      final parts = line.split("\t");
      final [libraryId, name, stage, placeNotation] = parts;
      methods.add(
        MethodData(
          libraryId: int.parse(libraryId),
          name: name,
          stage: int.parse(stage),
          placeNotation: placeNotation,
        ),
      );
    }

    return MethodLibrary(methods: methods);
  }

  List<MethodData> search(String query) {
    if (kIsWeb) {
      final b = methods
          .where((m) => m.name.toLowerCase().startsWith(query))
          .take(100);
      return b.toList();
    }

    final b = methods.map((m) {
      final name = m.name.toLowerCase();
      return (m, fuzzy.ratio(query, name) + (name.startsWith(query) ? 50 : 0));
    }).toList();
    b.sort((x, y) => -x.$2.compareTo(y.$2));
    return b.sublist(0, min(b.length, 100)).map((m) => (m.$1)).toList();
  }
}

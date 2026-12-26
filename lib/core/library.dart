import 'package:flutter/services.dart';

import 'model.dart';

class MethodLibrary {
  const MethodLibrary({required this.methods});

  final List<(MethodData, String)> methods;

  static Future<MethodLibrary> load() async {
    final List<(MethodData, String)> methods = [];

    final string = await rootBundle.loadString(
      "assets/method_library.tsv",
      cache: false,
    );
    for (final line in string.split("\n")) {
      if (line.isEmpty) continue;
      final parts = line.split("\t");
      final [libraryId, name, stage, placeNotation] = parts;
      methods.add((
        MethodData(
          libraryId: int.parse(libraryId),
          name: name,
          stage: int.parse(stage),
          placeNotation: placeNotation,
        ),
        name.toLowerCase(),
      ));
    }

    return MethodLibrary(methods: methods);
  }

  List<MethodData> search(String query) {
    if (query.isEmpty) {
      return [for (final (m, _) in methods) m];
    }
    final queryChars = query.split('');

    final scored = [
      for (final (m, name) in methods) (m, fuzzyMatch(name, queryChars)),
    ];
    scored.sort((x, y) => x.$2.compareTo(y.$2));

    return [for (final (m, _) in scored) m];
  }
}

int fuzzyMatch(String target, List<String> query) {
  int score = 0;
  int start = 0;
  for (int i = 0; i < query.length; i++) {
    int inx = target.indexOf(query[i], start);
    if (inx == -1) {
      score += 100;
      continue;
    }
    int dist = inx - start;
    score += dist;
    if (query[i] == " ") {
    } else if (dist == 0) {
      score -= 1;
    }
    start = inx + 1;
  }
  score += target.length - start;
  return score;
}

// ignore_for_file: avoid_print

import 'dart:io';
import 'dart:math';

import 'package:xml/xml.dart';

String stageName(int stage) {
  return switch (stage) {
    2 => "Two",
    3 => "Singles",
    4 => "Minimus",
    5 => "Doubles",
    6 => "Minor",
    7 => "Triples",
    8 => "Major",
    9 => "Caters",
    10 => "Royal",
    11 => "Cinques",
    12 => "Maximus",
    13 => "Sextuples",
    14 => "Fourteen",
    15 => "Septuples",
    16 => "Sixteen",
    _ => throw ArgumentError.value(stage),
  };
}

String concatWords(String? a, String? b) {
  a = a ?? "";
  b = b ?? "";
  return (a.isNotEmpty && b.isNotEmpty) ? "$a $b" : "$a$b";
}

void main(List<String> args) async {
  final inFile = File(args.isNotEmpty ? args[0] : ".local/CCCBR_methods.xml");
  final document = XmlDocument.parse(inFile.readAsStringSync());

  final outFile = File('method_library.tsv').openWrite();

  final List<(String, int)> methods = [];

  for (final ms
      in document.getElement("collection")!.findElements("methodSet")) {
    final props = ms.getElement('properties')!;
    final stage = int.parse(props.getElement('stage')!.innerText);
    if (stage > 16) continue;
    // var suffix = stageName(stage);

    // final classification = props.getElement("classification")!;
    // final className = classification.innerText;
    // if (className.isNotEmpty && className != "Hybrid") {
    //   suffix = "$className $suffix";
    // }
    // if (classification.getAttribute("little") == "true" &&
    //     className.isNotEmpty) {
    //   suffix = "Little $suffix";
    // }
    // if (classification.getAttribute("differential") == "true") {
    //   suffix = "Differential $suffix";
    // }

    for (final method in ms.findElements("method")) {
      final idAttr = method.getAttribute("id")!;
      if (idAttr.codeUnitAt(0) != "m".codeUnitAt(0)) {
        print('error id $idAttr');
      }
      final id = int.parse(idAttr.substring(1));

      // final name = method.getElement("name")!.innerText;
      final title = method.getElement("title")!.innerText;
      // if (title != concatWords(name, suffix)) {
      //   print('error $name | $suffix | $title');
      // }

      final placeNotation = method.getElement("notation")!.innerText;

      final firstPerformance = method
          .findAllElements("date")
          .map((e) => int.parse(e.innerText.replaceAll("-", "")))
          .fold(99999999, min);

      methods.add((
        [id.toString(), title, stage.toString(), placeNotation].join("\t"),
        firstPerformance,
      ));
    }
  }

  methods.sort((a, b) => a.$2.compareTo(b.$2));

  for (final (s, _) in methods) {
    outFile.writeln(s);
  }
  outFile.close();
}

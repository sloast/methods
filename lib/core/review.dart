import 'package:flutter/material.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:methods/db/repo.dart';

import 'method.dart';
import 'model.dart';
import 'prefs.dart';

enum ReviewStep { learning, reviewing, done }

enum QuestionType { blueline, nextPlaceBell }

abstract class QuestionController {
  String get name;
  ParsedMethod get parsed;
  int get placeBell;
  int get errors;
  QuestionType get type;

  void done();
  void error();
}

class ReviewController extends ChangeNotifier implements QuestionController {
  ReviewController({
    required this.repo,
    required this.prefs,
    required this.scheduler,
    required this.method,
    required this.card,
    required this.onSave,
  }) : _step = card.learned ? .reviewing : .learning,
       _type = switch (card.type) {
         .placeBell => prefs.testOrder ? .nextPlaceBell : .blueline,
       },
       _errors = 0,
       parsed = method.data.parse();

  static final ratings = [
    fsrs.Rating.again,
    fsrs.Rating.hard,
    fsrs.Rating.good,
    fsrs.Rating.easy,
  ];

  final Repository repo;
  final Prefs prefs;
  final fsrs.Scheduler scheduler;

  final Method method;
  final MethodCard card;
  @override
  final ParsedMethod parsed;
  final void Function() onSave;

  @override
  String get name => method.data.name;

  ReviewStep _step;
  ReviewStep get step => _step;

  QuestionType _type;
  @override
  QuestionType get type => _type;

  int _errors;
  @override
  int get errors => _errors;

  @override
  int get placeBell => card.placeBell;

  List<({fsrs.Card card, fsrs.ReviewLog reviewLog})> reviewed = [];

  fsrs.Rating _rating = .again;
  fsrs.Rating get rating => _rating;
  set rating(fsrs.Rating value) {
    _rating = value;
    notifyListeners();
  }

  @override
  void error() {
    _errors++;
    notifyListeners();
  }

  @override
  void done() {
    switch ((step, type)) {
      case (.learning, _):
        _step = .reviewing;
      case (.reviewing, .nextPlaceBell):
        _type = .blueline;
      case (.reviewing, _):
        {
          _step = .done;
          reviewed = [
            for (final r in fsrs.Rating.values)
              scheduler.reviewCard(card.card, r),
          ];
          rating = switch (errors) {
            0 => .good,
            _ => .again,
          };
        }
      case (.done, _):
        {}
    }
    notifyListeners();
  }

  Future<void> saveReview() async {
    final selected = reviewed[rating.index];
    await Future.wait([
      repo.updateCard(card.id, card: selected.card, learned: true),
      repo.createReviewLog(selected.reviewLog),
    ]);
    onSave();
  }
}

class PracticeController extends ChangeNotifier implements QuestionController {
  PracticeController({
    required this.data,
    required this.placeBell,
    required this.type,
    required this.onDone,
  }) : errors = 0,
       parsed = data.parse();

  @override
  String get name => data.name;
  final MethodData data;
  @override
  final ParsedMethod parsed;
  @override
  final int placeBell;
  @override
  int errors;
  @override
  final QuestionType type;

  final void Function() onDone;

  @override
  void done() {
    onDone();
  }

  @override
  void error() {
    errors++;
    notifyListeners();
  }
}

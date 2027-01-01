import 'package:flutter/material.dart';

import '../util/util.dart';

class Header extends StatelessWidget {
  const Header({
    super.key,
    required this.text,
    this.padding = const .only(left: 16, top: 16),
  });

  final String text;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    child: Text(
      text,
      style: context.textTheme.titleMedium?.copyWith(
        color: Theme.of(context).colorScheme.primary,
      ),
      textAlign: .start,
    ),
  );
}

class TileGroup extends StatelessWidget {
  const TileGroup({
    super.key,
    this.outer = GroupedTile.defaultOuter,
    this.inner = GroupedTile.defaultInner,
    this.scrollable = false,
    required this.children,
  });

  final double outer;
  final double inner;
  final bool scrollable;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final cs = [
      for (final (i, c) in children.indexed)
        GroupedTile(index: i, length: children.length, child: c),
    ];
    return scrollable
        ? ListView(
            children: [
              for (final c in cs) Padding(padding: .only(bottom: 2), child: c),
            ],
          )
        : Column(spacing: 2, children: cs);
  }
}

class GroupedTile extends StatelessWidget {
  const GroupedTile({
    super.key,
    required this.index,
    required this.length,
    this.outer = defaultOuter,
    this.inner = defaultInner,
    this.color,
    this.padding,
    required this.child,
  });

  static const double defaultOuter = 16;
  static const double defaultInner = 4;

  final int index;
  final int length;
  final double outer;
  final double inner;
  final Color? color;
  final EdgeInsets? padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final w = Material(
      color: color ?? context.colorScheme.surfaceContainer,
      clipBehavior: .antiAlias,
      borderRadius: .vertical(
        top: .circular(index == 0 ? outer : inner),
        bottom: .circular(index == length - 1 ? outer : inner),
      ),
      child: child,
    );
    if (padding != null) {
      return Padding(padding: padding!, child: w);
    }
    return w;
  }
}

class CustomPageViewScrollPhysics extends ScrollPhysics {
  const CustomPageViewScrollPhysics({super.parent});

  @override
  CustomPageViewScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return CustomPageViewScrollPhysics(parent: buildParent(ancestor)!);
  }

  @override
  SpringDescription get spring =>
      SpringDescription.withDampingRatio(mass: .2, stiffness: 100, ratio: 1);

  @override
  Tolerance toleranceFor(ScrollMetrics metrics) {
    return Tolerance(distance: 1, velocity: 100);
  }
}

class StageIcon extends StatelessWidget {
  const StageIcon(this.stage, {super.key, this.child});

  final int stage;
  final Widget? child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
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
              style: .new(fontSize: 18, fontWeight: .w900, color: Colors.black),
            ),
      ),
    ),
  );
}

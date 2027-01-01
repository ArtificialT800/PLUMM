import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'dart:io';

const double wideBreakpoint = 840;
const double pageMaxWidth = 960;

bool isWideLayout(BuildContext context) => Platform.isWindows && MediaQuery.sizeOf(context).width >= wideBreakpoint;

class PageGutter extends StatelessWidget {
  final Widget Function(BuildContext context, double gutter) builder;

  const PageGutter({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final spare = constraints.maxWidth - pageMaxWidth;
        return builder(context, Platform.isWindows && spare > 0 ? spare / 2 : 0);
      },
    );
  }
}

class PageAppBar extends StatelessWidget implements PreferredSizeWidget {
  final AppBar bar;

  const PageAppBar(this.bar, {super.key});

  @override
  Size get preferredSize => bar.preferredSize;

  @override
  Widget build(BuildContext context) {
    return PageGutter(
      builder: (context, gutter) => Padding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        child: bar,
      ),
    );
  }
}

class DesktopScrollBehavior extends MaterialScrollBehavior {
  const DesktopScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {...super.dragDevices, PointerDeviceKind.mouse};
}
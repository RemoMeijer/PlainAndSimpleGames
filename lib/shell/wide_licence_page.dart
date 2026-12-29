// Adapted from Flutter's LicensePage (package material_ui 1.11.1, lib/src/about.dart).
// Copyright 2013 The Flutter Authors. All rights reserved. Use of that code is governed by a
// BSD-style licence, shown in this very page under "flutter".
//
// Only the wide (side-by-side) layout is copied, with three changes (PO 2026-12-09): the back bar
// is one row (Flutter adds an empty second one), the app's name and "Powered by Flutter" stay put
// above the package list instead of scrolling away (unless the window is too short for both), and
// the licence card starts at the top instead of one bar lower in a sheet to drag up. Everything
// else looks as Flutter draws it.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// The licence page: Flutter's own on narrow screens, the adapted wide layout from
/// [wideFrom] dp on.
class AppLicencePage extends StatelessWidget {
  const AppLicencePage({super.key, required this.applicationName});

  /// Flutter's own switch to side by side.
  static const wideFrom = 840.0;

  final String applicationName;

  @override
  Widget build(BuildContext context) => MediaQuery.widthOf(context) >= wideFrom
      ? _WideLicencePage(applicationName: applicationName)
      : LicensePage(applicationName: applicationName);
}

const double _cardElevation = 4;
const double _masterViewWidth = 320;
const double _gutter = 24; // Flutter's gutter from 720 dp on
const double _textVerticalSeparation = 18;

/// Under a body this tall, a name block that stays put leaves the package list too little room
/// (a sideways phone, at large text none at all), so it scrolls with the list. Tablets are
/// taller.
const double _nameScrollsBelow = 480;

class _WideLicencePage extends StatefulWidget {
  const _WideLicencePage({required this.applicationName});

  final String applicationName;

  @override
  State<_WideLicencePage> createState() => _WideLicencePageState();
}

class _WideLicencePageState extends State<_WideLicencePage> {
  final Future<_LicenseData> _licenses = LicenseRegistry.licenses
      .fold<_LicenseData>(
        _LicenseData(),
        (_LicenseData prev, LicenseEntry license) => prev..addLicense(license),
      )
      .then((_LicenseData data) => data..sortPackages());

  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<_LicenseData>(
      future: _licenses,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final ready = data != null && data.packages.isNotEmpty;
        return Stack(
          children: [
            Scaffold(
              appBar: AppBar(
                title: Text(
                  MaterialLocalizations.of(context).licensesPageTitle,
                ),
              ),
              body: Align(
                alignment: AlignmentDirectional.centerStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _masterViewWidth),
                  child: Material(
                    color: theme.cardColor,
                    elevation: _cardElevation,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final short = constraints.maxHeight < _nameScrollsBelow;
                        final about = _AboutProgram(
                          name: widget.applicationName,
                        );
                        final list = ready
                            ? _packagesList(
                                context,
                                data,
                                header: short ? about : null,
                              )
                            : snapshot.connectionState == ConnectionState.done
                            ? const SizedBox.shrink()
                            : const Center(child: CircularProgressIndicator());
                        if (!short) {
                          return Column(
                            children: [
                              about,
                              Expanded(child: list),
                            ],
                          );
                        }
                        return ready
                            ? list
                            : SingleChildScrollView(
                                child: Column(children: [about, list]),
                              );
                      },
                    ),
                  ),
                ),
              ),
            ),
            // The licence card, beside the list, from the top of the screen down.
            SafeArea(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: _masterViewWidth - _cardElevation,
                  end: _gutter,
                ),
                child: !ready
                    ? const SizedBox.shrink()
                    : AnimatedSwitcher(
                        transitionBuilder: (child, animation) =>
                            const FadeUpwardsPageTransitionsBuilder()
                                .buildTransitions<void>(
                                  null,
                                  null,
                                  animation,
                                  null,
                                  child,
                                ),
                        duration: const Duration(milliseconds: 500),
                        child: SizedBox.expand(
                          key: ValueKey(_selected),
                          child: Card(
                            color: theme.cardColor,
                            elevation: _cardElevation,
                            clipBehavior: Clip.antiAlias,
                            margin: const EdgeInsets.symmetric(
                              horizontal: _cardElevation,
                            ),
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(3),
                              ),
                            ),
                            child: _PackageLicensePage(
                              packageName: data.packages[_selected],
                              licenseEntries: data.entriesOf(_selected),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// [header], if any, scrolls above the first package.
  Widget _packagesList(
    BuildContext context,
    _LicenseData data, {
    Widget? header,
  }) {
    final safeArea = MediaQuery.paddingOf(context);
    return ListView.builder(
      padding: EdgeInsets.only(
        left: safeArea.left,
        right: safeArea.right,
        bottom: safeArea.bottom,
      ),
      itemCount: data.packages.length + (header == null ? 0 : 1),
      itemBuilder: (context, item) {
        if (header != null && item == 0) return header;
        final index = header == null ? item : item - 1;
        final theme = Theme.of(context);
        final selected = index == _selected;
        return Ink(
          color: selected ? theme.highlightColor : theme.cardColor,
          child: ListTile(
            title: Text(data.packages[index]),
            subtitle: Text(
              MaterialLocalizations.of(context)
                  .licensesPackageDetailText(data.entriesOf(index).length),
            ),
            selected: selected,
            onTap: () => setState(() => _selected = index),
          ),
        );
      },
    );
  }
}

/// The app's name and "Powered by Flutter", as Flutter shows them at the top of its list.
class _AboutProgram extends StatelessWidget {
  const _AboutProgram({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _gutter, vertical: 24),
      child: Column(
        children: [
          Text(
            name,
            style: textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: _textVerticalSeparation),
          Text(
            AppLocalizations.of(context).shellLicencesPoweredBy,
            style: textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Every licence and the packages each belongs to; the app's own package first, then A to Z.
class _LicenseData {
  final List<LicenseEntry> licenses = [];
  final Map<String, List<int>> packageLicenseBindings = {};
  final List<String> packages = [];
  String? firstPackage;

  void addLicense(LicenseEntry entry) {
    for (final package in entry.packages) {
      if (!packageLicenseBindings.containsKey(package)) {
        packageLicenseBindings[package] = [];
        firstPackage ??= package;
        packages.add(package);
      }
      packageLicenseBindings[package]!.add(licenses.length);
    }
    licenses.add(entry);
  }

  void sortPackages() => packages.sort((a, b) {
    if (a == firstPackage) return -1;
    if (b == firstPackage) return 1;
    return a.toLowerCase().compareTo(b.toLowerCase());
  });

  List<LicenseEntry> entriesOf(int package) => [
    for (final i in packageLicenseBindings[packages[package]]!) licenses[i],
  ];
}

/// One package's licences under its pinned name, as in Flutter's side-by-side layout.
class _PackageLicensePage extends StatefulWidget {
  const _PackageLicensePage({
    required this.packageName,
    required this.licenseEntries,
  });

  final String packageName;
  final List<LicenseEntry> licenseEntries;

  @override
  State<_PackageLicensePage> createState() => _PackageLicensePageState();
}

class _PackageLicensePageState extends State<_PackageLicensePage> {
  final List<Widget> _licenses = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_initLicenses());
  }

  /// Splits each licence into paragraphs between frames, as Flutter does.
  Future<void> _initLicenses() async {
    for (final license in widget.licenseEntries) {
      if (!mounted) return;
      final paragraphs = await SchedulerBinding.instance
          .scheduleTask<List<LicenseParagraph>>(
            license.paragraphs.toList,
            Priority.animation,
            debugLabel: 'License',
          );
      if (!mounted) return;
      setState(() {
        _licenses.add(
          const Padding(padding: EdgeInsets.all(18), child: Divider()),
        );
        for (final paragraph in paragraphs) {
          if (paragraph.indent == LicenseParagraph.centeredIndent) {
            _licenses.add(
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  paragraph.text,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          } else {
            _licenses.add(
              Padding(
                padding: EdgeInsetsDirectional.only(
                  top: 8,
                  start: 16.0 * paragraph.indent,
                ),
                child: Text(paragraph.text),
              ),
            );
          }
        }
      });
    }
    if (mounted) setState(() => _loaded = true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final safeArea = MediaQuery.paddingOf(context);
    final items = [
      ..._licenses,
      if (!_loaded)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: CircularProgressIndicator()),
        ),
    ];
    return DefaultTextStyle(
      style: theme.textTheme.bodySmall!,
      child: CustomScrollView(
        slivers: [
          SliverAppBar(
            automaticallyImplyLeading: false,
            pinned: true,
            backgroundColor: theme.cardColor,
            title: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.packageName, style: theme.textTheme.titleLarge),
                Text(
                  MaterialLocalizations.of(context)
                      .licensesPackageDetailText(widget.licenseEntries.length),
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.only(
              left: _gutter + safeArea.left,
              right: _gutter + safeArea.right,
              bottom: _gutter + safeArea.bottom,
            ),
            sliver: SliverList.builder(
              itemCount: items.length,
              itemBuilder: (context, index) => Localizations.override(
                locale: const Locale('en', 'US'),
                context: context,
                child: items[index],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

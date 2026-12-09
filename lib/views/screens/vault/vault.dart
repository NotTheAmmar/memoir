import 'package:flutter_exit_app/flutter_exit_app.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/models/routes.dart';
import 'package:memoir/views/screens/vault/widgets/containers_builder.dart';
import 'package:memoir/views/screens/vault/widgets/empty_vault.dart';
import 'package:memoir/views/sheets/new_container.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Main Page of the Application
class VaultPage extends StatefulWidget {
  const VaultPage({super.key});

  @override
  State<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends State<VaultPage> {
  DateTime _lastBackPressed = DateTime.fromMillisecondsSinceEpoch(0);
  bool _allowPop = false;
  late Future<List<my.Container>> _containers;

  @override
  void initState() {
    super.initState();
    _containers = SQLite.getContainers();
  }

  void _onPopInvoked(bool didPop) {
    final DateTime now = DateTime.now();

    if (now.difference(_lastBackPressed) > const Duration(seconds: 2)) {
      _lastBackPressed = now;
      _allowPop = true;

      context.messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 1, milliseconds: 500),
          showCloseIcon: true,
          content: Text("Press Back to Exit"),
        ),
      );

      Future.delayed(const Duration(seconds: 2), () => _allowPop = false);
    } else {
      if (_allowPop) FlutterExitApp.exitApp();
    }
  }

  void _refreshContainers() {
    setState(() {
      _containers = SQLite.getContainers();
    });
  }

  void _navigateToSettings() {
    final Future result = context.navigator.pushNamed(Routes.settings);
    result.then((value) {
      if (value ?? false) _refreshContainers();
    });
  }

  void _showNewContainerPage() {
    context.navigator
        .push<bool>(
          MaterialPageRoute(builder: (_) => const NewContainerSheet()),
        )
        .then((needRefresh) {
          if (needRefresh ?? false) _refreshContainers();
        });
  }

  Widget _futureBuilder(
    BuildContext context,
    AsyncSnapshot<List<my.Container>> snapshot,
  ) {
    if (snapshot.hasError) {
      throw FlutterError(snapshot.error.toString());
    }

    if (!snapshot.hasData) {
      return const Center(child: CircularProgressIndicator());
    }

    if (snapshot.data == null || snapshot.data!.isEmpty) {
      return const EmptyVault();
    }

    return ContainersBuilder(
      containers: snapshot.data!,
      refreshContainers: _refreshContainers,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) => _onPopInvoked(didPop),
      child: Scaffold(
        appBar: AppBar(
          leading: const Padding(
            padding: EdgeInsets.all(9),
            child: MemoirLogoMark(size: 34, withHero: true),
          ),
          title: Text(
            "MEMOIR",
            style: context.textTheme.titleMedium?.copyWith(letterSpacing: 2.2),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: RetroSquareIconButton(
                tooltip: 'Settings',
                onPressed: _navigateToSettings,
                icon: const FaIcon(FontAwesomeIcons.gear, size: 17),
              ),
            ),
          ],
        ),
        body: RetroBackdrop(
          child: FutureBuilder<List<my.Container>>(
            initialData: const [],
            future: _containers,
            builder: _futureBuilder,
          ),
        ),
        floatingActionButton: FloatingActionButton(
          tooltip: "New Container",
          onPressed: _showNewContainerPage,
          child: const FaIcon(FontAwesomeIcons.plus),
        ),
      ),
    );
  }
}

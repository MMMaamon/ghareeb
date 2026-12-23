import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../community/state.dart';
import '../data/demo.dart';
import '../ghareeb_app.dart';
import 'session_mode.dart';
import 'trial_store.dart';

final restartDemoProvider = Provider<VoidCallback?>((_) => null);

/// A new persona must not reuse any navigator state, drafts or providers.
/// Trial-only launches never receive access to the normal preference store.
class DemoBoundary extends StatefulWidget {
  const DemoBoundary({
    required SharedPreferences store,
    this.embedded = false,
    super.key,
  }) : _device = store;
  const DemoBoundary.trial({this.embedded = false, super.key}) : _device = null;
  final SharedPreferences? _device;
  final bool embedded;

  @override
  State<DemoBoundary> createState() => _DemoBoundaryState();
}

class _DemoBoundaryState extends State<DemoBoundary> {
  late TrialStore? _guest = widget._device == null ? TrialStore() : null;
  SharedPreferences get _store => _guest ?? widget._device!;
  late DemoRepository _repository = DemoRepository(_store);

  void _replace({required bool temporary}) {
    if (!mounted) return;
    setState(() {
      _guest?.retire();
      _guest = temporary || widget._device == null ? TrialStore() : null;
      _repository = DemoRepository(_store);
    });
  }

  @override
  void dispose() {
    _guest?.retire();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ProviderScope(
    key: ObjectKey(_repository),
    overrides: [
      repositoryProvider.overrideWithValue(_repository),
      localStoreProvider.overrideWithValue(_store),
      if (_guest == null)
        restartDemoProvider.overrideWithValue(() => _replace(temporary: false)),
      sessionControlsProvider.overrideWithValue((
        temporary: _guest != null,
        trialOnly: widget._device == null,
        change: () => _replace(temporary: _guest == null),
      )),
    ],
    child: GhareebApp(embedded: widget.embedded),
  );
}

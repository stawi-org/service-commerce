import 'dart:async';

import 'package:antinvestor_auth_runtime/antinvestor_auth_runtime.dart'
    as runtime;
import 'package:console/features/auth/data/auth_state_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRuntime implements runtime.AuthRuntime {
  _FakeRuntime(this._state);

  runtime.AuthState _state;
  final _controller = StreamController<runtime.AuthState>.broadcast();

  void emit(runtime.AuthState next) {
    _state = next;
    _controller.add(next);
  }

  @override
  runtime.AuthState get state => _state;

  @override
  Stream<runtime.AuthState> get authStateStream => _controller.stream;

  @override
  Future<void> dispose() async {
    await _controller.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  ProviderContainer containerFor(_FakeRuntime rt) {
    final container = ProviderContainer(
      overrides: [runtime.authRuntimeProvider.overrideWithValue(rt)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('initializing starts in loading', () async {
    final rt = _FakeRuntime(runtime.AuthState.initializing);
    addTearDown(rt.dispose);
    final container = containerFor(rt);
    final sub = container.listen(consoleAuthStateProvider, (_, _) {});
    addTearDown(sub.close);

    expect(
      await container.read(consoleAuthStateProvider.future),
      AuthState.loading,
    );
    rt.emit(runtime.AuthState.unauthenticated);
    await _flush();
    expect(
      container.read(consoleAuthStateProvider).value,
      AuthState.unauthenticated,
    );
  });

  test(
    'cold-start restore error stays loading, never unauthenticated',
    () async {
      final rt = _FakeRuntime(runtime.AuthState.initializing);
      addTearDown(rt.dispose);
      final container = containerFor(rt);
      final sub = container.listen(consoleAuthStateProvider, (_, _) {});
      addTearDown(sub.close);
      await container.read(consoleAuthStateProvider.future);

      rt.emit(runtime.AuthState.error);
      await _flush();
      expect(container.read(consoleAuthStateProvider).value, AuthState.loading);
    },
  );

  test(
    'refreshing and transient errors preserve authenticated state',
    () async {
      final rt = _FakeRuntime(runtime.AuthState.initializing);
      addTearDown(rt.dispose);
      final container = containerFor(rt);
      final sub = container.listen(consoleAuthStateProvider, (_, _) {});
      addTearDown(sub.close);
      await container.read(consoleAuthStateProvider.future);

      rt.emit(runtime.AuthState.authenticated);
      await _flush();
      expect(
        container.read(consoleAuthStateProvider).value,
        AuthState.authenticated,
      );

      rt.emit(runtime.AuthState.refreshing);
      await _flush();
      expect(
        container.read(consoleAuthStateProvider).value,
        AuthState.authenticated,
      );

      rt.emit(runtime.AuthState.error);
      await _flush();
      expect(
        container.read(consoleAuthStateProvider).value,
        AuthState.authenticated,
      );

      rt.emit(runtime.AuthState.unauthenticated);
      await _flush();
      expect(
        container.read(consoleAuthStateProvider).value,
        AuthState.unauthenticated,
      );
    },
  );
}

part of 'world.dart';

/// Local registration uses the standard client-side credential and wrapped
/// envelope. Never accepts a real session or returns the raw password or code.
extension LocalAccounts on LocalWorld {
  void leave() {
    viewer = '';
    account = null;
  }

  void join(Json data) {
    final owner = _accounts[account];
    if (owner == null ||
        owner['member'] != null ||
        data['adult'] != true ||
        data['avatar'] is! int) {
      throw const CommunityError('gh_invalid');
    }
    viewer = addMember(data['avatar'] as int);
    owner['member'] = viewer;
    publicKeys[viewer] = (owner['vault'] as Json)['pub'] as String;
  }

  Json accountAction(Json data) {
    const ok = <String, dynamic>{'ok': true};
    if (data['op'] == 'logout') {
      leave();
      return ok;
    }
    final name = (data['username'] as String? ?? '').trim().toLowerCase();
    final op = data['op'];
    if (name.isEmpty || name.length > 24) {
      throw const CommunityError('gh_invalid');
    }
    if (op != 'rotate' && (account != null || viewer.isNotEmpty)) {
      throw const CommunityError('gh_session');
    }
    // A simultaneous local test must never let the two panes adopt the
    // same protected account, or reset it while the other is still signed in.
    if (_otherSide?.account == name) throw const CommunityError('gh_busy');
    if (op == 'register' && _otherSide != null && _accounts.length >= 8) {
      throw const CommunityError('gh_limit');
    }
    final previous = _accounts[name];
    final old = previous?['vault'] as Json?;
    final proof = data['password'];
    final fresh = data['vault'] as Json?;
    bool token(Object? v) =>
        v is String && RegExp(r'^[a-f0-9]{64}$').hasMatch(v);
    bool validVault(Json? v) =>
        v != null &&
        v['pub'] is String &&
        v['wrapped'] is String &&
        v['backup'] is String &&
        token(v['proof']);
    if (op == 'recoverStart' || op == 'recoverFinish') {
      if (previous == null ||
          old == null ||
          !token(data['proof']) ||
          old['proof'] != data['proof']) {
        throw const CommunityError('gh_recovery');
      }
      if (op == 'recoverStart') return {'ok': true, 'vault': old};
      if (!token(proof) ||
          !validVault(fresh) ||
          fresh!['pub'] != old['pub'] ||
          fresh['proof'] == old['proof']) {
        throw const CommunityError('gh_recovery');
      }
      previous
        ..['credential'] = proof
        ..['vault'] = fresh;
      return ok;
    }
    if (!token(proof)) throw const CommunityError('gh_invalid');
    if (op == 'register') {
      if (previous != null) throw const CommunityError('gh_taken');
      if (!validVault(fresh)) throw const CommunityError('gh_invalid');
      _accounts[name] = {'credential': proof, 'vault': fresh};
    } else if (op == 'login' || op == 'rotate') {
      if (previous == null || old == null || previous['credential'] != proof) {
        throw const CommunityError('gh_login');
      }
      if (op == 'rotate') {
        if (account != name ||
            !validVault(fresh) ||
            fresh!['pub'] != old['pub'] ||
            fresh['proof'] == old['proof']) {
          throw const CommunityError('gh_login');
        }
        previous['vault'] = fresh;
        return ok;
      }
    } else {
      throw const CommunityError('gh_invalid');
    }
    account = name;
    viewer = _accounts[name]!['member'] as String? ?? '';
    return {
      'ok': true,
      'vault': _accounts[name]!['vault'],
      'token': (uuid() + uuid()).replaceAll('-', ''),
    };
  }
}

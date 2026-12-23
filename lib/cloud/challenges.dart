part of 'community.dart';

/// A neutral question from the bundled catalogue. The bearer token is kept
/// in memory for the next RPC, never copied into a board or a journal.
final class ChallengePreview {
  ChallengePreview._(this._remote, this._token, Scenario scenario)
    : scenarioId = scenario.id,
      question = scenario.question,
      options = Map.unmodifiable({
        for (final entry in scenario.options.entries)
          if (entry.key != 'other') entry.key: entry.value,
      });

  final RemoteCommunity _remote;
  final String _token;
  final String scenarioId, question;
  final Map<String, String> options;
}

/// Disposable G1 lab only. No route, deep link, analytics or storage.
final class PilotChallenges {
  const PilotChallenges(this._remote);
  final RemoteCommunity _remote;

  static final _tokenPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  static String _field(Object? data, String key) {
    // Fail closed on unexpected fields, including identifying metadata.
    if (data is Json && data.length == 1 && data[key] is String) {
      return data[key] as String;
    }
    throw const CommunityError('gh_unavailable');
  }

  Future<String> create(ScenarioDay day, {required bool consent}) async {
    if (!consent) throw const CommunityError('gh_consent');
    final mine = day.mine;
    if (mine == null ||
        mine.dayId != day.dayId ||
        !day.scenario.comparable ||
        mine.optionId == 'other' ||
        !day.scenario.options.containsKey(mine.optionId)) {
      throw const CommunityError('gh_missing');
    }
    final token = await _remote._rpc('gh_create_challenge', {
      'p_day': day.dayId,
      'p_option': mine.optionId,
      'p_consent': consent,
    });
    if (token is! String || !_tokenPattern.hasMatch(token)) {
      throw const CommunityError('gh_unavailable');
    }
    return token;
  }

  Future<ChallengePreview> preview(String token) async {
    if (!_tokenPattern.hasMatch(token)) {
      throw const CommunityError('gh_missing');
    }
    final data = await _remote._rpc('gh_preview_challenge', {'p_token': token});
    final id = _field(data, 'scenario_id');
    for (final scenario in scenarios) {
      if (scenario.id == id && scenario.comparable) {
        return ChallengePreview._(_remote, token, scenario);
      }
    }
    throw const CommunityError('gh_unavailable');
  }

  Future<String> guess(ChallengePreview card, String option) async {
    if (!identical(card._remote, _remote)) {
      throw const CommunityError('gh_phone');
    }
    if (!card.options.containsKey(option)) {
      throw const CommunityError('gh_invalid');
    }
    final data = await _remote._rpc('gh_guess_challenge', {
      'p_token': card._token,
      'p_guess': option,
    });
    final revealed = _field(data, 'option_id');
    if (!card.options.containsKey(revealed)) {
      throw const CommunityError('gh_unavailable');
    }
    return revealed;
  }

  Future<void> revoke(String token) async {
    if (!_tokenPattern.hasMatch(token)) {
      throw const CommunityError('gh_missing');
    }
    await _remote.mutate('gh_revoke_challenge', {'p_token': token});
  }
}

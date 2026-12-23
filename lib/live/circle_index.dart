part of 'network.dart';

// Neither an account change nor a new board may reuse a previous reader's
// contexts. A follow/unfollow can filter the same index without rebuilding it.
final _circleCache = Expando<CircleIndex>();
CircleIndex _circleIndex(Community board) =>
    _circleCache[board] ??= CircleIndex(board);

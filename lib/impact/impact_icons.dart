import 'package:flutter/material.dart';
import 'impact.dart';

extension ImpactIcon on ImpactKind {
  IconData get icon => switch (this) {
    ImpactKind.understood => Icons.forum_outlined,
    ImpactKind.perspective => Icons.lightbulb_outline_rounded,
    ImpactKind.laughter => Icons.sentiment_very_satisfied_rounded,
    ImpactKind.support => Icons.volunteer_activism_outlined,
    ImpactKind.relief => Icons.spa_outlined,
  };
}

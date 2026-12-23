import 'package:flutter/material.dart';

import '../../core/theme/gym_theme.dart';
import 'muscle_focus_value.dart';

extension MuscleColorRoleTheme on MuscleColorRole {
  Color resolve(GymColors colors) => switch (this) {
    MuscleColorRole.accent => colors.accent,
    MuscleColorRole.peach => colors.peach,
    MuscleColorRole.electric => colors.electric,
    MuscleColorRole.purple => colors.purple,
    MuscleColorRole.green => colors.green,
    MuscleColorRole.amber => colors.amber,
  };
}

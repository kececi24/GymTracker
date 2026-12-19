import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../onboarding/data/onboarding_options.dart';
import '../../../onboarding/presentation/widgets/onboarding_widgets.dart';

import 'profile_card.dart';

class EditProfileSheet extends StatefulWidget {
  const EditProfileSheet({
    super.key,
    required this.profile,
    required this.themeMode,
    required this.initialImperial,
    required this.onSave,
    this.onUnitPreferenceChanged,
  });

  final Map<String, dynamic> profile;
  final ThemeMode themeMode;
  final bool initialImperial;
  final ValueChanged<bool>? onUnitPreferenceChanged;
  final Future<Map<String, dynamic>> Function(Map<String, Object?> payload)
  onSave;

  @override
  State<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<EditProfileSheet> {
  late final TextEditingController _name;
  late final TextEditingController _age;
  late final TextEditingController _height;
  late final TextEditingController _heightInches;
  late final TextEditingController _weight;
  late String _heightUnit;
  late String _weightUnit;
  bool? _selectedImperial;
  String? _sex;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
    _name = TextEditingController(
      text: profile['displayName'] as String? ?? '',
    );
    _age = TextEditingController(text: '${profile['age'] ?? ''}');
    final imperial = widget.initialImperial;
    _heightUnit = imperial ? 'ft' : 'cm';
    _weightUnit = imperial ? 'lb' : 'kg';
    final heightCm = profile['heightCm'] as num?;
    final totalInches = heightCm == null ? null : (heightCm / 2.54).round();
    _height = TextEditingController(
      text: heightCm == null
          ? ''
          : (imperial ? '${totalInches! ~/ 12}' : heightCm.toString()),
    );
    _heightInches = TextEditingController(
      text: totalInches == null ? '' : '${totalInches % 12}',
    );
    final weightKg = profile['weightKg'] as num?;
    _weight = TextEditingController(
      text: weightKg == null
          ? ''
          : (imperial
                ? '${(weightKg * 2.20462).round()}'
                : weightKg.toString()),
    );
    final rawSex = sexIdFromBackend(profile['sex'] as String?);
    _sex = rawSex.isEmpty ? null : rawSex;
  }

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _height.dispose();
    _heightInches.dispose();
    _weight.dispose();
    super.dispose();
  }

  void _changeHeightUnit(String unit) {
    if (unit == _heightUnit) return;
    final height = double.tryParse(_height.text.trim());
    if (unit == 'ft') {
      final totalInches = height == null ? null : (height / 2.54).round();
      _height.text = totalInches == null ? '' : '${totalInches ~/ 12}';
      _heightInches.text = totalInches == null ? '' : '${totalInches % 12}';
    } else {
      final feet = int.tryParse(_height.text.trim());
      final inchesInput = _heightInches.text.trim();
      final inches = inchesInput.isEmpty ? 0 : int.tryParse(inchesInput);
      _height.text =
          feet == null || inches == null || inches < 0 || inches >= 12
          ? ''
          : cmFromFeetAndInches(feet, inches).toString();
    }
    _selectedImperial = unit == 'ft';
    setState(() => _heightUnit = unit);
  }

  void _changeWeightUnit(String unit) {
    if (unit == _weightUnit) return;
    final value = double.tryParse(_weight.text.trim());
    _weight.text = value == null
        ? ''
        : (unit == 'lb'
              ? '${(value * 2.20462).round()}'
              : '${((value / 2.20462) * 10).round() / 10}');
    _selectedImperial = unit == 'lb';
    setState(() => _weightUnit = unit);
  }

  Future<void> _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final parsedAge = _age.text.trim().isEmpty
        ? null
        : int.tryParse(_age.text.trim());
    final heightInput = _height.text.trim();
    final inchesInput = _heightInches.text.trim();
    double? parsedHeight;
    if (heightInput.isNotEmpty) {
      if (_heightUnit == 'cm') {
        parsedHeight = double.tryParse(heightInput);
      } else {
        final feet = int.tryParse(heightInput);
        final inches = inchesInput.isEmpty ? 0 : int.tryParse(inchesInput);
        if (feet != null && inches != null && inches >= 0 && inches < 12) {
          parsedHeight = cmFromFeetAndInches(feet, inches);
        }
      }
    }
    final weightInput = _weight.text.trim();
    final inputWeight = double.tryParse(weightInput);
    final parsedWeight = inputWeight == null
        ? null
        : _weightUnit == 'kg'
        ? inputWeight
        : ((inputWeight / 2.20462) * 10).round() / 10;
    if (_name.text.trim().isEmpty ||
        (_age.text.trim().isNotEmpty &&
            (parsedAge == null || parsedAge < 16 || parsedAge > 120)) ||
        (heightInput.isNotEmpty &&
            (parsedHeight == null ||
                parsedHeight <= 0 ||
                parsedHeight > 300)) ||
        (_heightUnit == 'ft' &&
            heightInput.isEmpty &&
            inchesInput.isNotEmpty) ||
        (weightInput.isNotEmpty &&
            (parsedWeight == null ||
                parsedWeight <= 0 ||
                parsedWeight > 500))) {
      setState(
        () => _error = 'Check the name, age, height, and weight values.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.onSave({
        'displayName': _name.text.trim(),
        'age': parsedAge,
        if (_sex != null) 'sex': _sex,
        'heightCm': parsedHeight,
        'weightKg': parsedWeight,
        'themePreference': themeModeToBackend(widget.themeMode),
      });
      if (!mounted) return;
      if (_selectedImperial != null) {
        widget.onUnitPreferenceChanged?.call(_selectedImperial!);
      }
      Navigator.pop(context, saved);
    } catch (error) {
      if (!mounted) return;
      var message = 'Could not save profile. Try again.';
      if (error is DioException) {
        final data = error.response?.data;
        if (data is Map) {
          final backendError = data['error'];
          if (backendError is String && backendError.trim().isNotEmpty) {
            message = backendError.trim();
          }
        }
      }
      setState(() {
        _saving = false;
        _error = message;
      });
    }
  }

  InputDecoration _fieldDecoration(String label, IconData icon) {
    final colors = context.gym;
    return InputDecoration(
      labelText: label,
      labelStyle: GymTypography.body(fontSize: 12, color: colors.muted),
      floatingLabelStyle: GymTypography.body(
        fontSize: 12,
        color: colors.accent,
      ),
      prefixIcon: Icon(icon, size: 19, color: colors.muted),
      filled: true,
      fillColor: colors.fill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: colors.hairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: colors.accent, width: 1.5),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    Key? key,
    int? maxLength,
    TextInputType? keyboardType,
  }) => TextField(
    key: key,
    controller: controller,
    maxLength: maxLength,
    keyboardType: keyboardType,
    style: GymTypography.body(fontSize: 14, color: context.gym.text),
    decoration: _fieldDecoration(label, icon),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(12, 14, 18, 14),
              decoration: BoxDecoration(
                color: colors.background,
                border: Border(bottom: BorderSide(color: colors.hairline)),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back to profile',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.arrow_back, color: colors.text),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'EDIT PROFILE',
                      style: GymTypography.display(
                        fontSize: 21,
                        color: colors.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ProfileCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SectionHeading(title: 'Account Details'),
                          const SizedBox(height: 16),
                          _textField(
                            key: const ValueKey('edit-profile-name'),
                            controller: _name,
                            label: 'Display name',
                            icon: Icons.badge_outlined,
                            maxLength: 120,
                          ),
                          const SizedBox(height: 12),
                          _textField(
                            key: const ValueKey('edit-profile-age'),
                            controller: _age,
                            label: 'Age',
                            icon: Icons.cake_outlined,
                            keyboardType: TextInputType.number,
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            key: const ValueKey('edit-profile-sex'),
                            initialValue: _sex,
                            style: GymTypography.body(
                              fontSize: 14,
                              color: colors.text,
                            ),
                            dropdownColor: colors.card,
                            decoration: _fieldDecoration(
                              'Sex (Body map view)',
                              Icons.person_outline,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'male',
                                child: Text('Male'),
                              ),
                              DropdownMenuItem(
                                value: 'female',
                                child: Text('Female'),
                              ),
                            ],
                            onChanged: (value) => setState(() => _sex = value),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    ProfileCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SectionHeading(title: 'Body Metrics'),
                          const SizedBox(height: 14),
                          _EditUnitHeading(
                            label: 'HEIGHT',
                            toggle: InlineUnitToggle(
                              values: const ['cm', 'ft'],
                              selected: _heightUnit,
                              onSelected: _changeHeightUnit,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _textField(
                                  key: const ValueKey('edit-profile-height'),
                                  controller: _height,
                                  label: _heightUnit == 'cm'
                                      ? 'Height cm'
                                      : 'Feet',
                                  icon: Icons.height,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                ),
                              ),
                              if (_heightUnit == 'ft') ...[
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _textField(
                                    key: const ValueKey(
                                      'edit-profile-height-inches',
                                    ),
                                    controller: _heightInches,
                                    label: 'Inches',
                                    icon: Icons.straighten,
                                    keyboardType: TextInputType.number,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 18),
                          _EditUnitHeading(
                            label: 'WEIGHT',
                            toggle: InlineUnitToggle(
                              values: const ['kg', 'lb'],
                              selected: _weightUnit,
                              onSelected: _changeWeightUnit,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _textField(
                            key: const ValueKey('edit-profile-weight'),
                            controller: _weight,
                            label: 'Weight $_weightUnit',
                            icon: Icons.monitor_weight_outlined,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    ProfileCard(
                      child: Row(
                        children: [
                          Icon(
                            Icons.tune_outlined,
                            size: 18,
                            color: colors.muted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Edit training goals, experience, equipment, and reminders in Goals & Preferences.',
                              style: GymTypography.body(
                                fontSize: 12,
                                color: colors.muted,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      ProfileCard(
                        child: Row(
                          children: [
                            Icon(Icons.error_outline, color: colors.accent),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _error!,
                                style: GymTypography.body(
                                  fontSize: 12,
                                  color: colors.accent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      key: const ValueKey('edit-profile-save'),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 52),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: _saving ? null : _submit,
                      child: Text(
                        _saving ? 'SAVING…' : 'SAVE PROFILE',
                        style: GymTypography.display(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: .8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditUnitHeading extends StatelessWidget {
  const _EditUnitHeading({required this.label, required this.toggle});

  final String label;
  final Widget toggle;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 8,
      children: [
        Text(
          label,
          style: GymTypography.display(
            fontSize: 12,
            letterSpacing: 1.2,
            color: colors.muted,
          ),
        ),
        toggle,
      ],
    );
  }
}

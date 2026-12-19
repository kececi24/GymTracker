import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../onboarding/data/onboarding_options.dart';
import '../../../onboarding/presentation/widgets/onboarding_widgets.dart';
import '../../domain/weight_formatters.dart';
import '../unit_preference.dart';

import 'profile_card.dart';

class EditProfileSheet extends StatefulWidget {
  const EditProfileSheet({
    super.key,
    required this.profile,
    required this.themeMode,
    required this.initialPreference,
    required this.onSave,
  });

  final Map<String, dynamic> profile;
  final ThemeMode themeMode;
  final bool? initialPreference;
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
  bool? _selectedImperial;
  late bool _imperial;
  num? _heightCm;
  num? _weightKg;
  late String _renderedHeight;
  late String _renderedInches;
  late String _renderedWeight;
  String get _heightUnit => _imperial ? 'ft' : 'cm';
  String get _weightUnit => weightUnit(imperial: _imperial);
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
    _selectedImperial = widget.initialPreference;
    _imperial = resolveImperialUnits(_selectedImperial);
    _heightCm = profile['heightCm'] as num?;
    _weightKg = profile['weightKg'] as num?;
    _height = TextEditingController();
    _heightInches = TextEditingController();
    _weight = TextEditingController();
    _renderMeasurements();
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

  void _renderMeasurements() {
    final height = _heightCm;
    final weight = _weightKg;
    final inches = height == null ? null : (height / 2.54).round();
    _renderedHeight = height == null
        ? ''
        : _imperial
        ? '${inches! ~/ 12}'
        : formatWeightNumber(height.toDouble());
    _renderedInches = _imperial && inches != null ? '${inches % 12}' : '';
    _renderedWeight = weight == null
        ? ''
        : formatWeightInput(weight, imperial: _imperial);
    _height.text = _renderedHeight;
    _heightInches.text = _renderedInches;
    _weight.text = _renderedWeight;
  }

  void _changeUnits(String unit) {
    if (_saving) return;
    final preference = parseMeasurementUnitPreference(unit);
    if (preference == _selectedImperial) return;
    final imperial = resolveImperialUnits(preference);
    if (_imperial != imperial) {
      final height = _readHeight();
      final weight = _readWeight();
      if (!_measurementsAreValid(height, weight)) {
        setState(
          () => _error = 'Check your height and weight before changing units.',
        );
        return;
      }
      _heightCm = height;
      _weightKg = weight;
      _imperial = imperial;
      _renderMeasurements();
    }
    setState(() {
      _selectedImperial = preference;
      _error = null;
    });
  }

  num? _readHeight() {
    final heightInput = _height.text.trim();
    final inchesInput = _heightInches.text.trim();
    if (heightInput == _renderedHeight && inchesInput == _renderedInches) {
      return _heightCm;
    }
    if (heightInput.isEmpty) return null;
    if (!_imperial) return double.tryParse(heightInput);
    final feet = int.tryParse(heightInput);
    final inches = inchesInput.isEmpty ? 0 : int.tryParse(inchesInput);
    if (feet == null || inches == null || inches < 0 || inches >= 12) {
      return null;
    }
    return cmFromFeetAndInches(feet, inches);
  }

  num? _readWeight() {
    final weightInput = _weight.text.trim();
    if (weightInput == _renderedWeight) return _weightKg;
    final value = double.tryParse(weightInput);
    if (value == null || !value.isFinite) return null;
    final max = double.parse(formatWeightInput(500, imperial: _imperial));
    if (value <= 0 || value > max) return null;
    final kg = weightFromDisplay(value, imperial: _imperial);
    return roundWeightToStoragePrecision(kg);
  }

  bool _measurementsAreValid(num? height, num? weight) =>
      (_height.text.trim().isEmpty
          ? !_imperial || _heightInches.text.trim().isEmpty
          : height != null && height.isFinite && height > 0 && height <= 300) &&
      (_weight.text.trim().isEmpty ||
          (weight != null && weight.isFinite && weight > 0 && weight <= 500));

  Future<void> _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final ageText = _age.text.trim();
    final parsedAge = int.tryParse(ageText);
    final parsedHeight = _readHeight();
    final parsedWeight = _readWeight();
    if (_name.text.trim().isEmpty ||
        (ageText.isNotEmpty &&
            (parsedAge == null || parsedAge < 16 || parsedAge > 120)) ||
        !_measurementsAreValid(parsedHeight, parsedWeight)) {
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
        if (_selectedImperial != widget.initialPreference)
          measurementUnitPreferenceKey: measurementUnitPreferenceValue(
            _selectedImperial,
          ),
      });
      if (!mounted) return;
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
    return PopScope(
      canPop: !_saving,
      child: SafeArea(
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
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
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
                              onChanged: (value) =>
                                  setState(() => _sex = value),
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
                              label: 'MEASUREMENT UNITS',
                              toggle: InlineUnitToggle(
                                values: const ['auto', 'kg', 'lb'],
                                selected: measurementUnitPreferenceValue(
                                  _selectedImperial,
                                ),
                                onSelected: _changeUnits,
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
                            _textField(
                              key: const ValueKey('edit-profile-weight'),
                              controller: _weight,
                              label: 'Weight $_weightUnit',
                              icon: Icons.monitor_weight_outlined,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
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

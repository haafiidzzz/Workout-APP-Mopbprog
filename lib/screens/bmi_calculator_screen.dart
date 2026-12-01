import 'package:flutter/material.dart';

import '../utils/app_colors.dart';

enum _BmiCategory {
  underweight('Underweight', '< 18.5', AppColors.blue),
  normal('Normal', '18.5 to < 25', AppColors.green),
  overweight('Overweight', '25 to < 27', AppColors.orange),
  obesity('Obesity', '≥ 27', AppColors.red);

  const _BmiCategory(this.label, this.range, this.color);

  final String label;
  final String range;
  final Color color;

  // Adult BMI thresholds from Indonesia's 2023 Health Survey (Kemenkes).
  static _BmiCategory from(double bmi) => switch (bmi) {
    < _normalMin => underweight,
    < _normalUpper => normal,
    < _obesityMin => overweight,
    _ => obesity,
  };
}

const _normalMin = 18.5;
const _normalUpper = 25.0;
const _obesityMin = 27.0;

class BmiCalculatorScreen extends StatefulWidget {
  const BmiCalculatorScreen({
    super.key,
    required this.onSave,
    this.initialWeight,
    this.initialHeight,
  });

  final double? initialWeight;
  final double? initialHeight;
  final Future<bool> Function(double weight, double height) onSave;

  static const minWeight = 30.0;
  static const maxWeight = 300.0;
  static const minHeight = 100.0;
  static const maxHeight = 250.0;

  @override
  State<BmiCalculatorScreen> createState() => _BmiCalculatorScreenState();
}

class _BmiCalculatorScreenState extends State<BmiCalculatorScreen> {
  late double _weight;
  late double _height;
  late bool _usesExample;
  bool _showInfo = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _weight = (widget.initialWeight ?? 65).clamp(
      BmiCalculatorScreen.minWeight,
      BmiCalculatorScreen.maxWeight,
    );
    _height = (widget.initialHeight ?? 170).clamp(
      BmiCalculatorScreen.minHeight,
      BmiCalculatorScreen.maxHeight,
    );
    _usesExample = widget.initialWeight == null || widget.initialHeight == null;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final saved = await widget.onSave(_weight, _height);
      if (mounted && saved) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Body measurements saved.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save measurements. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final heightM = _height / 100;
    final heightSquared = heightM * heightM;
    final bmi = _weight / heightSquared;
    final category = _BmiCategory.from(bmi);

    return Scaffold(
      backgroundColor: AppColors.background(context),
      appBar: AppBar(
        title: const Text(
          'BMI Calculator',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
        backgroundColor: AppColors.background(context),
        foregroundColor: AppColors.primaryText(context),
        leadingWidth: 68,
        leading: ModalRoute.of(context)?.canPop == true
            ? Padding(
                padding: const EdgeInsets.only(left: 20),
                child: Center(
                  child: IconButton.filledTonal(
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).backButtonTooltip,
                    onPressed: () => Navigator.of(context).maybePop(),
                    style: _appBarButton(context),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                ),
              )
            : null,
        actions: [
          IconButton.filledTonal(
            tooltip: _showInfo ? 'Hide BMI information' : 'About BMI',
            isSelected: _showInfo,
            style: _appBarButton(context),
            icon: const Icon(Icons.info_outline_rounded),
            selectedIcon: const Icon(Icons.info_rounded),
            onPressed: () => setState(() => _showInfo = !_showInfo),
          ),
          const SizedBox(width: 20),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                if (_showInfo) ...[
                  const _BmiInformation(),
                  const SizedBox(height: 12),
                ],
                _resultCard(bmi, category),
                const SizedBox(height: 12),
                _MeasurementSlider(
                  label: 'Weight',
                  unit: 'kg',
                  value: _weight,
                  min: BmiCalculatorScreen.minWeight,
                  max: BmiCalculatorScreen.maxWeight,
                  step: 0.5,
                  enabled: !_saving,
                  onChanged: (value) => setState(() {
                    _weight = value;
                    _usesExample = false;
                  }),
                ),
                const SizedBox(height: 12),
                _MeasurementSlider(
                  label: 'Height',
                  unit: 'cm',
                  value: _height,
                  min: BmiCalculatorScreen.minHeight,
                  max: BmiCalculatorScreen.maxHeight,
                  step: 1,
                  enabled: !_saving,
                  onChanged: (value) => setState(() {
                    _height = value;
                    _usesExample = false;
                  }),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _referenceCard(
                        'Reference weight',
                        '${(_normalMin * heightSquared).toStringAsFixed(1)}–${(_normalUpper * heightSquared).toStringAsFixed(1)} kg',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _referenceCard('Category range', category.range),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  onPressed: _saving || _usesExample ? null : _save,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(_saving ? 'Saving…' : 'Save measurements'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  ButtonStyle _appBarButton(BuildContext context) => IconButton.styleFrom(
    fixedSize: const Size.square(44),
    foregroundColor: AppColors.primaryText(context),
    backgroundColor: AppColors.cardBackground(context),
  );

  Widget _resultCard(double bmi, _BmiCategory category) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: RadialGradient(
        center: Alignment.topRight,
        radius: .9,
        colors: [
          Color.alphaBlend(
            category.color.withValues(alpha: .28),
            AppPalette.dark.cardBackground,
          ),
          AppPalette.dark.cardBackground,
        ],
      ),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: AppPalette.dark.cardBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _usesExample ? 'Example BMI' : 'Your BMI',
          style: const TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Text(
              bmi.toStringAsFixed(1),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 62,
                height: 1.1,
                fontWeight: FontWeight.w900,
              ),
            ),
            DecoratedBox(
              decoration: ShapeDecoration(
                color: category.color,
                shape: const StadiumBorder(),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                child: Text(
                  category.label,
                  style: const TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _BmiGauge(bmi: bmi),
        const SizedBox(height: 12),
        Text(
          _usesExample
              ? 'Adjust the sliders to calculate your BMI.'
              : 'Adult BMI is a screening measure based on height and weight.',
          style: const TextStyle(color: Colors.white70, height: 1.4),
        ),
      ],
    ),
  );

  Widget _referenceCard(String label, String value) => _BmiCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: AppColors.secondaryText(context))),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}

class _BmiGauge extends StatelessWidget {
  const _BmiGauge({required this.bmi});

  final double bmi;
  static const _bounds = [15.0, _normalMin, _normalUpper, _obesityMin, 35.0];

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: LayoutBuilder(
        builder: (context, box) {
          double offset(double value) =>
              box.maxWidth *
              (value.clamp(_bounds.first, _bounds.last) - _bounds.first) /
              (_bounds.last - _bounds.first);
          return SizedBox(
            height: 40,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 5,
                  height: 9,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < _BmiCategory.values.length; i++)
                          Expanded(
                            flex: ((_bounds[i + 1] - _bounds[i]) * 10).round(),
                            child: ColoredBox(
                              color: _BmiCategory.values[i].color,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: offset(bmi) - 9,
                  top: 0,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(
                        color: AppPalette.dark.cardBackground,
                        width: 3,
                      ),
                    ),
                  ),
                ),
                for (final (value, label) in [
                  (_normalMin, '18.5'),
                  (_normalUpper, '25'),
                  (_obesityMin, '27'),
                ])
                  Positioned(
                    left: offset(value) - 16,
                    width: 32,
                    top: 20,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _MeasurementSlider extends StatelessWidget {
  const _MeasurementSlider({
    required this.label,
    required this.unit,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final String unit;
  final double value;
  final double min;
  final double max;
  final double step;
  final bool enabled;
  final ValueChanged<double> onChanged;

  String _display(double value) =>
      '${value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1)} $unit';

  @override
  Widget build(BuildContext context) => _BmiCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(
              label,
              style: TextStyle(color: AppColors.secondaryText(context)),
            ),
            Text(
              _display(value),
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            _stepButton(context, increase: false),
            Expanded(
              child: Semantics(
                label: label,
                child: Slider(
                  value: value,
                  min: min,
                  max: max,
                  divisions: ((max - min) / step).round(),
                  activeColor: AppColors.green,
                  inactiveColor: AppColors.inputBackground(context),
                  semanticFormatterCallback: _display,
                  onChanged: enabled ? onChanged : null,
                ),
              ),
            ),
            _stepButton(context, increase: true),
          ],
        ),
      ],
    ),
  );

  Widget _stepButton(BuildContext context, {required bool increase}) {
    final next = (value + (increase ? step : -step)).clamp(min, max);
    return IconButton.filledTonal(
      tooltip: '${increase ? 'Increase' : 'Decrease'} ${label.toLowerCase()}',
      onPressed: enabled && next != value ? () => onChanged(next) : null,
      style: IconButton.styleFrom(
        foregroundColor: AppColors.primaryText(context),
        backgroundColor: AppColors.inputBackground(context),
      ),
      icon: Icon(increase ? Icons.add_rounded : Icons.remove_rounded, size: 20),
    );
  }
}

class _BmiInformation extends StatelessWidget {
  const _BmiInformation();

  @override
  Widget build(BuildContext context) => _BmiCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'About adult BMI',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'BMI = weight (kg) ÷ height² (m). The ranges below follow Indonesia’s 2023 Health Survey.',
        ),
        const SizedBox(height: 8),
        for (final category in _BmiCategory.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Icon(Icons.circle, size: 8, color: category.color),
                const SizedBox(width: 8),
                Expanded(child: Text(category.label)),
                Text(category.range),
              ],
            ),
          ),
      ],
    ),
  );
}

class _BmiCard extends StatelessWidget {
  const _BmiCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.cardBackground(context),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: AppColors.cardBorder(context)),
    ),
    child: child,
  );
}

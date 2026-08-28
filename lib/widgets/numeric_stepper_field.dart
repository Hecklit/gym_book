import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class WeightStepperField extends StatefulWidget {
  final double initialWeight;
  final ValueChanged<double> onChanged;
  final double step;

  const WeightStepperField({
    super.key,
    required this.initialWeight,
    required this.onChanged,
    this.step = 2.5,
  });

  @override
  State<WeightStepperField> createState() => _WeightStepperFieldState();
}

class _WeightStepperFieldState extends State<WeightStepperField> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialWeight % 1 == 0 ? widget.initialWeight.toInt().toString() : widget.initialWeight.toString(),
    );
  }

  @override
  void didUpdateWidget(covariant WeightStepperField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialWeight != widget.initialWeight) {
      final text = widget.initialWeight % 1 == 0 ? widget.initialWeight.toInt().toString() : widget.initialWeight.toString();
      if (_controller.text != text) {
        _controller.text = text;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _adjust(double delta) {
    final cur = double.tryParse(_controller.text) ?? widget.initialWeight;
    final next = (cur + delta).clamp(0.0, 999.0);
    final text = next % 1 == 0 ? next.toInt().toString() : next.toString();
    _controller.text = text;
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              isDense: true,
            ),
            onChanged: (val) {
              final parsed = double.tryParse(val);
              if (parsed != null) widget.onChanged(parsed);
            },
          ),
        ),
        const SizedBox(width: 2),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () => _adjust(widget.step),
              child: const Icon(Icons.arrow_drop_up, size: 18, color: AppTheme.accentCyan),
            ),
            InkWell(
              onTap: () => _adjust(-widget.step),
              child: const Icon(Icons.arrow_drop_down, size: 18, color: AppTheme.accentCyan),
            ),
          ],
        ),
      ],
    );
  }
}

class RepsStepperField extends StatefulWidget {
  final int initialReps;
  final ValueChanged<int> onChanged;
  final int step;

  const RepsStepperField({
    super.key,
    required this.initialReps,
    required this.onChanged,
    this.step = 1,
  });

  @override
  State<RepsStepperField> createState() => _RepsStepperFieldState();
}

class _RepsStepperFieldState extends State<RepsStepperField> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialReps.toString());
  }

  @override
  void didUpdateWidget(covariant RepsStepperField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialReps != widget.initialReps) {
      if (_controller.text != widget.initialReps.toString()) {
        _controller.text = widget.initialReps.toString();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _adjust(int delta) {
    final cur = int.tryParse(_controller.text) ?? widget.initialReps;
    final next = (cur + delta).clamp(0, 999);
    _controller.text = next.toString();
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              isDense: true,
            ),
            onChanged: (val) {
              final parsed = int.tryParse(val);
              if (parsed != null) widget.onChanged(parsed);
            },
          ),
        ),
        const SizedBox(width: 2),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () => _adjust(widget.step),
              child: const Icon(Icons.arrow_drop_up, size: 18, color: AppTheme.accentCyan),
            ),
            InkWell(
              onTap: () => _adjust(-widget.step),
              child: const Icon(Icons.arrow_drop_down, size: 18, color: AppTheme.accentCyan),
            ),
          ],
        ),
      ],
    );
  }
}

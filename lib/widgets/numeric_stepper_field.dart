import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class WeightStepperField extends StatefulWidget {
  final double initialWeight;
  final ValueChanged<double> onChanged;
  final double step;
  final bool enabled;

  const WeightStepperField({
    super.key,
    required this.initialWeight,
    required this.onChanged,
    this.step = 2.5,
    this.enabled = true,
  });

  @override
  State<WeightStepperField> createState() => _WeightStepperFieldState();
}

class _WeightStepperFieldState extends State<WeightStepperField> {
  late TextEditingController _controller;
  late FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialWeight % 1 == 0 ? widget.initialWeight.toInt().toString() : widget.initialWeight.toString(),
    );
    _focusNode = FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus && widget.enabled) {
      _selectAll();
    }
  }

  void _selectAll() {
    if (!widget.enabled) return;
    Future.microtask(() {
      if (mounted && _controller.text.isNotEmpty) {
        _controller.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _controller.text.length,
        );
      }
    });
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
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _adjust(double delta) {
    if (!widget.enabled) return;
    final cur = double.tryParse(_controller.text) ?? widget.initialWeight;
    final next = (cur + delta).clamp(0.0, 999.0);
    final text = next % 1 == 0 ? next.toInt().toString() : next.toString();
    _controller.text = text;
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: widget.enabled ? AppTheme.surfaceBg : AppTheme.surfaceBg.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: widget.enabled ? AppTheme.cardBorder : AppTheme.cardBorder.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          // Decrement button (-) on the left
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(7)),
              onTap: widget.enabled ? () => _adjust(-widget.step) : null,
              child: SizedBox(
                width: 18,
                height: double.infinity,
                child: Icon(
                  Icons.remove,
                  size: 13,
                  color: widget.enabled ? AppTheme.accentCyan : AppTheme.textMuted.withValues(alpha: 0.25),
                ),
              ),
            ),
          ),
          // Center TextField
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              readOnly: !widget.enabled,
              onTap: widget.enabled ? _selectAll : null,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: widget.enabled ? AppTheme.textPrimary : AppTheme.textSecondary,
              ),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onChanged: widget.enabled
                  ? (val) {
                      final parsed = double.tryParse(val);
                      if (parsed != null) widget.onChanged(parsed);
                    }
                  : null,
            ),
          ),
          // Increment button (+) on the right
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(7)),
              onTap: widget.enabled ? () => _adjust(widget.step) : null,
              child: SizedBox(
                width: 18,
                height: double.infinity,
                child: Icon(
                  Icons.add,
                  size: 13,
                  color: widget.enabled ? AppTheme.accentCyan : AppTheme.textMuted.withValues(alpha: 0.25),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RepsStepperField extends StatefulWidget {
  final int initialReps;
  final ValueChanged<int> onChanged;
  final int step;
  final bool enabled;

  const RepsStepperField({
    super.key,
    required this.initialReps,
    required this.onChanged,
    this.step = 1,
    this.enabled = true,
  });

  @override
  State<RepsStepperField> createState() => _RepsStepperFieldState();
}

class _RepsStepperFieldState extends State<RepsStepperField> {
  late TextEditingController _controller;
  late FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialReps.toString());
    _focusNode = FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus && widget.enabled) {
      _selectAll();
    }
  }

  void _selectAll() {
    if (!widget.enabled) return;
    Future.microtask(() {
      if (mounted && _controller.text.isNotEmpty) {
        _controller.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _controller.text.length,
        );
      }
    });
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
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _adjust(int delta) {
    if (!widget.enabled) return;
    final cur = int.tryParse(_controller.text) ?? widget.initialReps;
    final next = (cur + delta).clamp(0, 999);
    _controller.text = next.toString();
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: widget.enabled ? AppTheme.surfaceBg : AppTheme.surfaceBg.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: widget.enabled ? AppTheme.cardBorder : AppTheme.cardBorder.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          // Decrement button (-) on the left
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(7)),
              onTap: widget.enabled ? () => _adjust(-widget.step) : null,
              child: SizedBox(
                width: 18,
                height: double.infinity,
                child: Icon(
                  Icons.remove,
                  size: 13,
                  color: widget.enabled ? AppTheme.accentCyan : AppTheme.textMuted.withValues(alpha: 0.25),
                ),
              ),
            ),
          ),
          // Center TextField
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              readOnly: !widget.enabled,
              onTap: widget.enabled ? _selectAll : null,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: widget.enabled ? AppTheme.textPrimary : AppTheme.textSecondary,
              ),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onChanged: widget.enabled
                  ? (val) {
                      final parsed = int.tryParse(val);
                      if (parsed != null) widget.onChanged(parsed);
                    }
                  : null,
            ),
          ),
          // Increment button (+) on the right
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(7)),
              onTap: widget.enabled ? () => _adjust(widget.step) : null,
              child: SizedBox(
                width: 18,
                height: double.infinity,
                child: Icon(
                  Icons.add,
                  size: 13,
                  color: widget.enabled ? AppTheme.accentCyan : AppTheme.textMuted.withValues(alpha: 0.25),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

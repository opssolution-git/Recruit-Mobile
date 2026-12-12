import 'dart:async';

import 'package:flutter/material.dart';

import '../i18n.dart';
import '../theme.dart';

class JobChoice {
  const JobChoice(this.value, this.label, {this.keywords = '', this.aliases = const []});
  final String value, label, keywords;
  final List<String> aliases;
}

/// Searchable mobile counterpart of the website's SelectField/ComboSelect.
/// The sheet stays above the keyboard and cannot clip inside a form card.
class JobSelectField extends StatelessWidget {
  const JobSelectField({
    super.key,
    required this.label,
    required this.value,
    required this.choices,
    required this.onChanged,
    this.enabled = true,
    this.allowCustom = false,
    this.clearable = true,
    this.validator,
    this.maxCustomLength = 120,
    this.onOpen,
  });
  final String label, value;
  final List<JobChoice> choices;
  final ValueChanged<String> onChanged;
  final bool enabled, allowCustom, clearable;
  final int maxCustomLength;
  final FormFieldValidator<String>? validator;
  final Future<void> Function()? onOpen;

  @override
  Widget build(BuildContext context) => FormField<String>(
    key: ValueKey(value),
    initialValue: value,
    validator: validator,
    enabled: enabled,
    builder: (state) {
      final selected = choices.where((c) => c.value == value).firstOrNull;
      final text = selected?.label ?? (value.startsWith('custom:') ? value.substring(7) : value);
      return Semantics(
        button: true,
        enabled: enabled,
        label: label,
        value: text,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: !enabled
              ? null
              : () async {
                  FocusManager.instance.primaryFocus?.unfocus();
                  if (onOpen != null) {
                    await onOpen!();
                    return;
                  }
                  final selected = await showModalBottomSheet<String>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    shape: const RoundedRectangleBorder(),
                    builder: (_) => JobChoiceSheet(label: label, value: value, choices: choices, allowCustom: allowCustom, clearable: clearable, maxCustomLength: maxCustomLength),
                  );
                  if (selected == null || !context.mounted) return;
                  state.didChange(selected);
                  onChanged(selected);
                },
          child: InputDecorator(
            isEmpty: text.isEmpty,
            decoration: InputDecoration(
              labelText: label,
              floatingLabelBehavior: FloatingLabelBehavior.always,
              enabled: enabled,
              // Locked until the field above is chosen: grey, so it doesn't look tappable.
              fillColor: enabled ? null : XC.bg,
              errorText: state.errorText,
              suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
            ),
            child: Text(
              text.isEmpty ? t('Choose…') : text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: enabled && text.isNotEmpty ? XC.ink : XC.ink3, fontSize: 14),
            ),
          ),
        ),
      );
    },
  );
}

class JobChoiceSheet extends StatefulWidget {
  const JobChoiceSheet({
    super.key,
    required this.label,
    required this.value,
    required this.choices,
    required this.allowCustom,
    required this.clearable,
    required this.maxCustomLength,
    this.onSelected,
    this.onClose,
    this.onBack,
    this.onSkip,
  });
  final String label, value;
  final List<JobChoice> choices;
  final bool allowCustom, clearable;
  final int maxCustomLength;
  final FutureOr<void> Function(String)? onSelected;
  final VoidCallback? onClose, onBack, onSkip;
  @override
  State<JobChoiceSheet> createState() => _ChoiceSheetState();
}

class _ChoiceSheetState extends State<JobChoiceSheet> {
  String query = '';
  bool selecting = false;

  Future<void> select(String value) async {
    if (selecting) return;
    if (widget.onSelected == null) {
      Navigator.pop(context, value);
      return;
    }
    setState(() => selecting = true);
    try {
      await widget.onSelected!(value);
    } finally {
      if (mounted) setState(() => selecting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = query.trim().toLowerCase();
    final shown = widget.choices.where((c) => q.isEmpty || '${c.label} ${c.value} ${c.keywords} ${c.aliases.join(' ')}'.toLowerCase().contains(q)).toList();
    final custom =
        widget.allowCustom &&
        q.isNotEmpty &&
        query.trim().length <= widget.maxCustomLength &&
        !widget.choices.any((c) => c.label.toLowerCase() == q || c.value.toLowerCase() == q || c.keywords.toLowerCase() == q || c.aliases.any((alias) => alias.toLowerCase() == q));
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: double.infinity,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (widget.onBack != null) IconButton(tooltip: t('Back'), onPressed: selecting ? null : widget.onBack, icon: const Icon(Icons.arrow_back_rounded)),
                  Expanded(child: Text(widget.label, style: tH2)),
                  if (widget.clearable) TextButton(onPressed: selecting ? null : () => select(''), child: Text(t('Clear'))),
                  IconButton(tooltip: t('Close'), onPressed: widget.onClose ?? () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
              if (selecting) const LinearProgressIndicator(),
              const SizedBox(height: 12),
              TextField(
                enabled: !selecting,
                decoration: InputDecoration(labelText: t('Search options'), prefixIcon: const Icon(Icons.search_rounded)),
                onChanged: (v) => setState(() => query = v),
              ),
              if (widget.onSkip != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(onPressed: selecting ? null : widget.onSkip, child: Text(t('Done'))),
                ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  itemCount: shown.length + (custom ? 1 : 0) + (shown.isEmpty && !custom ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == shown.length) {
                      if (!custom) {
                        return Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(t('No matching options'), style: tSub),
                        );
                      }
                      return ListTile(
                        leading: const Icon(Icons.add_rounded),
                        title: Text(t('Use “{name}”', {'name': query.trim()})),
                        onTap: selecting ? null : () => select('custom:${query.trim()}'),
                      );
                    }
                    final choice = shown[index];
                    final selected = choice.value == widget.value;
                    return ListTile(
                      selected: selected,
                      selectedColor: XC.primary,
                      selectedTileColor: XC.primarySoft,
                      title: Text(choice.label),
                      trailing: selected ? const Icon(Icons.check_rounded) : null,
                      onTap: selecting ? null : () => select(choice.value),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

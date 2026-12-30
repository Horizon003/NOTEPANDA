import 'package:flutter/material.dart';
import 'layout.dart';

class BlockForm extends StatefulWidget {
  const BlockForm(this.initial, {super.key});
  final StudyBlock initial;
  @override
  State<BlockForm> createState() => _BlockFormState();
}

class _BlockFormState extends State<BlockForm> {
  final form = GlobalKey<FormState>();
  late final item = widget.initial;
  late var title = item.title, subtitle = item.subtitle;
  late var tone = item.tone;
  late var action = item.action;
  late var span = item.span, year = item.year;
  late double width = (item.widthPercent ?? item.span * 50).toDouble(),
      height = (item.minHeight ?? 96).toDouble();
  late var visible = item.visible;
  late int? start = item.start, end = item.end;

  Future<void> pick(bool from) async {
    final ms = from ? start : end;
    final date = ms == null
        ? DateTime.now()
        : DateTime.fromMillisecondsSinceEpoch(ms);
    final day = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(1970),
      lastDate: DateTime(2099, 12, 31),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(date),
    );
    if (time == null || !mounted) return;
    final value = DateTime(
      day.year,
      day.month,
      day.day,
      time.hour,
      time.minute,
    ).millisecondsSinceEpoch;
    setState(() {
      if (from) {
        start = value;
      } else {
        end = value;
      }
    });
  }

  Widget dateField(bool from) {
    final ms = from ? start : end;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(from ? 'Starts' : 'Ends'),
      subtitle: Text(
        ms == null
            ? 'Any time'
            : DateTime.fromMillisecondsSinceEpoch(
                ms,
              ).toString().substring(0, 16),
      ),
      onTap: () => pick(from),
      trailing: ms == null
          ? const Icon(Icons.schedule)
          : IconButton(
              tooltip: 'Clear date',
              onPressed: () => setState(() {
                if (from) {
                  start = null;
                } else {
                  end = null;
                }
              }),
              icon: const Icon(Icons.clear),
            ),
    );
  }

  Widget choice<T>(
    String label,
    T value,
    List<T> values,
    ValueChanged<T> onChange,
    String Function(T) name,
  ) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: DropdownButtonFormField<T>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final option in values)
          DropdownMenuItem(value: option, child: Text(name(option))),
      ],
      onChanged: (v) {
        if (v != null) setState(() => onChange(v));
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final plain = [StudyType.divider, StudyType.spacer].contains(item.type);
    final invalid = start != null && end != null && start! >= end!;
    return AlertDialog(
      insetPadding: const EdgeInsets.all(12),
      scrollable: true,
      title: Text('Edit ${item.type.name}'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!plain) ...[
                TextFormField(
                  initialValue: title,
                  maxLength: 96,
                  decoration: const InputDecoration(labelText: 'Title'),
                  validator: (s) =>
                      s == null || s.trim().isEmpty ? 'Enter a title' : null,
                  onChanged: (s) => title = s,
                ),
                if (item.type != StudyType.button)
                  TextFormField(
                    initialValue: subtitle,
                    maxLength: 240,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Description'),
                    onChanged: (s) => subtitle = s,
                  ),
                if (action != null)
                  choice(
                    'Destination',
                    action!,
                    StudyAction.values,
                    (a) => action = a,
                    (a) => a.name,
                  ),
                if ([
                  StudyType.card,
                  StudyType.banner,
                  StudyType.announcement,
                ].contains(item.type))
                  choice(
                    'Background',
                    tone,
                    StudyTone.values,
                    (v) => tone = v,
                    (v) => v.name,
                  ),
              ],
              if (item.type == StudyType.card) ...[
                Text('Width · ${width.round()}%'),
                Slider(
                  value: width,
                  min: 50,
                  max: 100,
                  divisions: 50,
                  onChanged: (v) => setState(() => width = v),
                ),
                Text('Minimum height · ${height.round()} dp'),
                Slider(
                  value: height,
                  min: 96,
                  max: 480,
                  divisions: 48,
                  onChanged: (v) => setState(() => height = v),
                ),
              ] else
                choice(
                  'Width',
                  span,
                  [1, 2],
                  (v) => span = v,
                  (v) => v == 1 ? 'Half when space allows' : 'Full',
                ),
              choice(
                'Professional year',
                year,
                [0, 1, 2, 3, 4, 5],
                (v) => year = v,
                (v) => v == 0 ? 'All years' : 'Year $v',
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Visible'),
                value: visible,
                onChanged: (v) => setState(() => visible = v),
              ),
              dateField(true),
              dateField(false),
              if (invalid)
                Text(
                  'End must follow start.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: invalid
              ? null
              : () {
                  if (!form.currentState!.validate()) return;
                  Navigator.pop(
                    context,
                    item.change({
                      'title': title.trim(),
                      'subtitle': subtitle.trim(),
                      'action': action?.name,
                      'tone': tone.name,
                      'span': item.type == StudyType.card
                          ? (width == 50 ? 1 : 2)
                          : span,
                      if (item.type == StudyType.card &&
                          width != (item.widthPercent ?? item.span * 50))
                        'widthPercent': width.round(),
                      if (item.type == StudyType.card &&
                          height != (item.minHeight ?? 96))
                        'minHeight': height.round(),
                      'year': year,
                      'visible': visible,
                      'start': start,
                      'end': end,
                    }),
                  );
                },
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

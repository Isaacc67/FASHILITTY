import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

final _locationGroups = <String, List<String>>{
  for (final block in ['H', 'D', 'K', 'M', 'C'])
    block: [
      for (final floor in [1, 2])
        for (var room = 1; room <= 6; room++)
          'Block $block · Room $block${floor}0$room',
      if (block == 'D') 'Block D · Room D303E',
    ],
  'lectureHalls': [for (var hall = 1; hall <= 8; hall++) 'DK$hall'],
  'sportsFacilities': ['Badminton Hall', 'Swimming Pool', 'Gym'],
  'commonAreas': ['Library', 'Cafeteria'],
};

String _locationLabel(AppLocalizations strings, String location) {
  final room = RegExp(r'^Block ([A-Z]) · Room (\w+)$').firstMatch(location);
  return room == null
      ? strings.dataLabel(location)
      : strings.t('campusRoom', {'block': room[1]!, 'room': room[2]!});
}

class ReportLocationField extends StatelessWidget {
  const ReportLocationField({
    required this.value,
    required this.onChanged,
    super.key,
  });

  static const otherLocation = 'Other location';

  final String? value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return FormField<String>(
      initialValue: value,
      validator: (value) => value == null ? strings.t('selectLocation') : null,
      builder: (field) => Semantics(
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () async {
            FocusScope.of(context).unfocus();
            final selected = await showModalBottomSheet<String>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              builder: (_) => _LocationPicker(selected: field.value),
            );
            if (selected == null || !field.mounted) return;
            field.didChange(selected);
            onChanged(selected);
          },
          child: InputDecorator(
            isEmpty: field.value == null,
            decoration: InputDecoration(
              hintText: strings.t('location'),
              errorText: field.errorText,
              contentPadding: const EdgeInsets.fromLTRB(18, 18, 12, 18),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(22),
                borderSide: BorderSide.none,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    field.value == null
                        ? ''
                        : _locationLabel(strings, field.value!),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LocationPicker extends StatefulWidget {
  const _LocationPicker({required this.selected});

  final String? selected;

  @override
  State<_LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<_LocationPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final words = _query.toLowerCase().trim().split(RegExp(r'\s+'));
    final items = <Widget>[];
    for (final group in _locationGroups.entries) {
      final heading = group.key.length == 1
          ? strings.t('campusBlock', {'block': group.key})
          : strings.t(group.key);
      final matches = group.value.where((location) {
        final label = _locationLabel(strings, location);
        final searchable = '$heading $location $label'.toLowerCase();
        return words.every(searchable.contains);
      }).toList();
      if (matches.isEmpty) continue;

      items.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Semantics(
            header: true,
            child: Text(heading, style: theme.textTheme.titleMedium),
          ),
        ),
      );
      for (final location in matches) {
        final selected = widget.selected == location;
        items.add(
          ListTile(
            title: Text(_locationLabel(strings, location)),
            selected: selected,
            trailing: selected ? const Icon(Icons.check_rounded) : null,
            onTap: () => Navigator.of(context).pop(location),
          ),
        );
      }
    }

    if (items.isEmpty && _query.trim().isNotEmpty) {
      items.add(ListTile(title: Text(strings.t('noMatchingLocations'))));
    }
    const other = ReportLocationField.otherLocation;
    final otherSelected = widget.selected == other;
    items.add(
      ListTile(
        title: Text(_locationLabel(strings, other)),
        selected: otherSelected,
        trailing: otherSelected ? const Icon(Icons.check_rounded) : null,
        onTap: () => Navigator.of(context).pop(other),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .72,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        strings.t('selectLocationTitle'),
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: strings.close,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: TextField(
                  key: const Key('report-location-search'),
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: strings.t('searchLocations'),
                    prefixIcon: const Icon(Icons.search_rounded),
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  key: ValueKey(_query),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: items.length,
                  itemBuilder: (_, index) => items[index],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

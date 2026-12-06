import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/character.dart';
import '../models/dungeon.dart';
import '../models/dungeon_post.dart';
import '../models/role.dart';
import '../providers/dungeon_provider.dart';
import '../providers/post_provider.dart';
import '../providers/roster_provider.dart';

/// Create a dungeon run, or edit one when [existing] is passed.
///
/// When editing, the organizer is fixed (their sign-up anchors the post),
/// but they can change their own role if that role still has room.
class PostFormScreen extends StatefulWidget {
  const PostFormScreen({super.key, this.existing});

  final DungeonPost? existing;

  @override
  State<PostFormScreen> createState() => _PostFormScreenState();
}

class _PostFormScreenState extends State<PostFormScreen> {
  static const int maxGearItems = 5;
  static const int maxGearLength = 40;
  static const int maxNotesLength = 200;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _gearController;
  late final TextEditingController _notesController;

  String? _dungeonId;
  String? _organizerId;
  Role? _organizerRole;
  DateTime? _date; // date part only
  TimeOfDay? _time;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _gearController =
        TextEditingController(text: existing?.gearWants.join(', ') ?? '');
    _notesController = TextEditingController(text: existing?.notes ?? '');
    if (existing != null) {
      _dungeonId = existing.dungeonId;
      _organizerId = existing.organizerId;
      _organizerRole = existing.signUps[existing.organizerId];
      _date = DateUtils.dateOnly(existing.dateTime);
      _time = TimeOfDay.fromDateTime(existing.dateTime);
    }
  }

  @override
  void dispose() {
    _gearController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  /// Date and time combined, or null until both are picked.
  DateTime? get _dateTime {
    final date = _date, time = _time;
    if (date == null || time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  /// "Cruel Barb, Shadowfang" -> ["Cruel Barb", "Shadowfang"]
  static List<String> parseGear(String text) => text
      .split(',')
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();

  // ---------- validators ----------

  String? _validateDateTime() {
    final dateTime = _dateTime;
    if (dateTime == null) return 'Pick a date and a time';
    if (!dateTime.isAfter(DateTime.now())) return 'The run must be in the future';
    return null;
  }

  String? _validateRole(Role? role) {
    if (role == null) return 'Pick your role';
    final existing = widget.existing;
    // Switching roles on an existing run: the new role needs a free slot.
    if (existing != null &&
        role != existing.signUps[existing.organizerId] &&
        existing.filledCount(role) >= existing.neededCount(role)) {
      return 'The ${role.label} slots are already filled';
    }
    return null;
  }

  String? _validateGear(String? value) {
    final items = parseGear(value ?? '');
    if (items.length > maxGearItems) return 'List up to $maxGearItems items';
    if (items.any((item) => item.length > maxGearLength)) {
      return 'Keep each item under $maxGearLength characters';
    }
    return null;
  }

  // ---------- pickers ----------

  Future<void> _pickDate(FormFieldState<DateTime> field) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final current = _date;
    final picked = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: 90)),
      initialDate:
          (current != null && !current.isBefore(today)) ? current : today,
    );
    if (picked == null || !mounted) return;
    setState(() => _date = picked);
    field.didChange(_dateTime);
  }

  Future<void> _pickTime(FormFieldState<DateTime> field) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 20, minute: 0),
    );
    if (picked == null || !mounted) return;
    setState(() => _time = picked);
    field.didChange(_dateTime);
  }

  // ---------- save ----------

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final posts = context.read<PostProvider>();
    final gear = parseGear(_gearController.text);
    final notes = _notesController.text.trim();
    final existing = widget.existing;

    if (existing == null) {
      posts.add(DungeonPost(
        id: PostProvider.newId(),
        dungeonId: _dungeonId!,
        organizerId: _organizerId!,
        dateTime: _dateTime!,
        signUps: {_organizerId!: _organizerRole!},
        gearWants: gear,
        notes: notes,
      ));
    } else {
      posts.update(existing.copyWith(
        dungeonId: _dungeonId,
        dateTime: _dateTime,
        signUps: {...existing.signUps, existing.organizerId: _organizerRole!},
        gearWants: gear,
        notes: notes,
      ));
    }

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(_isEditing ? 'Run updated' : 'Run posted to the board'),
    ));
    Navigator.of(context).pop();
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final dungeonProvider = context.watch<DungeonProvider>();
    final roster = context.watch<RosterProvider>();
    final characters = [...roster.characters]
      ..sort((a, b) => a.name.compareTo(b.name));

    final organizer = _organizerId == null ? null : roster.byId(_organizerId!);
    final dungeon =
        _dungeonId == null ? null : dungeonProvider.byId(_dungeonId!);
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit run' : 'New dungeon run')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: characters.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Add a character to the roster before posting a run.',
                    textAlign: TextAlign.center,
                  ),
                )
              : Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  // A Column (not a ListView) keeps every field built, so
                  // validate() checks all of them even when scrolled off screen.
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _dungeonField(dungeonProvider.dungeons),
                        gap,
                        _organizerField(characters),
                        gap,
                        _roleField(organizer),
                        if (dungeon != null && organizer != null)
                          _levelWarning(dungeon, organizer),
                        gap,
                        _dateTimeField(),
                        gap,
                        TextFormField(
                          controller: _gearController,
                          decoration: const InputDecoration(
                            labelText: 'Gear wanted (optional)',
                            helperText: 'Separate items with commas',
                            border: OutlineInputBorder(),
                          ),
                          validator: _validateGear,
                        ),
                        gap,
                        TextFormField(
                          controller: _notesController,
                          decoration: const InputDecoration(
                            labelText: 'Notes (optional)',
                            border: OutlineInputBorder(),
                            alignLabelWithHint: true,
                          ),
                          maxLines: 3,
                          maxLength: maxNotesLength,
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          onPressed: _save,
                          icon: Icon(_isEditing ? Icons.save : Icons.send),
                          label: Text(_isEditing ? 'Save changes' : 'Post run'),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _dungeonField(List<Dungeon> dungeons) {
    return DropdownButtonFormField<String>(
      // Guard: the value must be in the list, or the dropdown asserts.
      initialValue: dungeons.any((d) => d.id == _dungeonId) ? _dungeonId : null,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Dungeon',
        border: OutlineInputBorder(),
      ),
      items: [
        for (final d in dungeons)
          DropdownMenuItem(
            value: d.id,
            child: Text('${d.name} (${d.levelRange})',
                overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (value) => setState(() => _dungeonId = value),
      validator: (value) => value == null ? 'Choose a dungeon' : null,
    );
  }

  Widget _organizerField(List<Character> characters) {
    return DropdownButtonFormField<String>(
      initialValue: _organizerId,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Organizer',
        helperText: _isEditing ? 'The organizer can’t be changed' : null,
        border: const OutlineInputBorder(),
      ),
      items: [
        for (final c in characters)
          DropdownMenuItem(
            value: c.id,
            child: Text('${c.name} · Lv ${c.level} ${c.wowClass.label}'),
          ),
      ],
      onChanged: _isEditing
          ? null
          : (value) {
              final picked =
                  value == null ? null : context.read<RosterProvider>().byId(value);
              setState(() {
                _organizerId = value;
                // Keep the role only if the new organizer can play it.
                final role = _organizerRole;
                if (role != null && (picked == null || !picked.canFill(role))) {
                  _organizerRole = null;
                }
                if (picked != null && picked.roles.length == 1) {
                  _organizerRole = picked.roles.first;
                }
              });
            },
      validator: (value) => value == null ? 'Choose who is organizing' : null,
    );
  }

  Widget _roleField(Character? organizer) {
    final roles = organizer == null
        ? const <Role>[]
        : (Role.values.where(organizer.canFill).toList());
    return DropdownButtonFormField<Role>(
      // A new key when the organizer changes resets the field's value.
      key: ValueKey('role-$_organizerId'),
      initialValue: roles.contains(_organizerRole) ? _organizerRole : null,
      decoration: const InputDecoration(
        labelText: 'Organizer’s role',
        border: OutlineInputBorder(),
      ),
      items: [
        for (final role in roles)
          DropdownMenuItem(value: role, child: Text(role.label)),
      ],
      onChanged: (value) => setState(() => _organizerRole = value),
      validator: _validateRole,
    );
  }

  Widget _levelWarning(Dungeon dungeon, Character organizer) {
    if (dungeon.fitsLevel(organizer.level, grace: 2)) {
      return const SizedBox.shrink();
    }
    final color = Theme.of(context).colorScheme.tertiary;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(Icons.warning_amber, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${organizer.name} is level ${organizer.level}; '
              '${dungeon.name} is for levels ${dungeon.levelRange}.',
              style: TextStyle(color: color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateTimeField() {
    final dateFormat = DateFormat('EEE, MMM d');
    return FormField<DateTime>(
      validator: (_) => _validateDateTime(),
      builder: (field) => InputDecorator(
        decoration: InputDecoration(
          labelText: 'Date and time',
          errorText: field.errorText,
          border: const OutlineInputBorder(),
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text(_date == null ? 'Pick date' : dateFormat.format(_date!)),
                onPressed: () => _pickDate(field),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.schedule, size: 18),
                label: Text(_time == null ? 'Pick time' : _time!.format(context)),
                onPressed: () => _pickTime(field),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

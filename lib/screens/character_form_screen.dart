import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/character.dart';
import '../models/race.dart';
import '../models/role.dart';
import '../models/wow_class.dart';
import '../providers/roster_provider.dart';

/// Add or edit a character. Pass [existing] to edit.
class CharacterFormScreen extends StatefulWidget {
  const CharacterFormScreen({super.key, this.existing});

  final Character? existing;

  @override
  State<CharacterFormScreen> createState() => _CharacterFormScreenState();
}

class _CharacterFormScreenState extends State<CharacterFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _levelController;
  late Race _race;
  WowClass? _wowClass; // null until a class valid for the race is picked
  late Set<Role> _roles;
  late bool _isMain;

  /// First and last name, each 2–12 letters (accents allowed), as
  /// WoW: Forever character names require.
  static final _namePattern =
      RegExp(r'^\p{L}{2,12} \p{L}{2,12}$', unicode: true);

  /// Trims and collapses repeated spaces: "  Kazzik   Gearspark " -> "Kazzik Gearspark".
  static String _cleanName(String raw) =>
      raw.trim().replaceAll(RegExp(r'\s+'), ' ');

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _levelController =
        TextEditingController(text: existing?.level.toString() ?? '');
    _race = existing?.race ?? Race.human;
    _wowClass = existing?.wowClass ?? WowClass.warrior;
    _roles = {...?existing?.roles};
    _isMain = existing?.isMain ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _levelController.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    final name = _cleanName(value ?? '');
    if (name.isEmpty) return 'Name is required';
    if (!_namePattern.hasMatch(name)) {
      return 'Enter a first and last name, each 2–12 letters';
    }
    final taken = context
        .read<RosterProvider>()
        .isNameTaken(name, exceptId: widget.existing?.id);
    if (taken) return '$name is already on the roster';
    return null;
  }

  String? _validateLevel(String? value) {
    final level = int.tryParse(value?.trim() ?? '');
    if (level == null) return 'Enter a level';
    if (level < 1 || level > Character.maxLevel) {
      return 'Level must be between 1 and ${Character.maxLevel}';
    }
    return null;
  }

  /// "kAZZik gEARspark" -> "Kazzik Gearspark", matching how the game
  /// capitalises names.
  String _formatName(String raw) => _cleanName(raw)
      .split(' ')
      .map((part) =>
          part[0].toUpperCase() + part.substring(1).toLowerCase())
      .join(' ');

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final character = Character(
      id: widget.existing?.id ?? RosterProvider.newId(),
      name: _formatName(_nameController.text),
      wowClass: _wowClass!,
      race: _race,
      roles: {..._roles},
      level: int.parse(_levelController.text.trim()),
      isMain: _isMain,
    );

    final roster = context.read<RosterProvider>();
    if (_isEditing) {
      roster.update(character);
    } else {
      roster.add(character);
    }

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(_isEditing
          ? 'Saved changes to ${character.name}'
          : 'Added ${character.name} to the roster'),
    ));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit character' : 'Add character'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            // A Column (not a ListView) keeps every field built, so
            // validate() checks all of them even when scrolled off screen.
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Character name',
                      hintText: 'First and last, e.g. Kazzik Gearspark',
                      border: OutlineInputBorder(),
                    ),
                    textCapitalization: TextCapitalization.words,
                    validator: _validateName,
                  ),
                  gap,
                  TextFormField(
                    controller: _levelController,
                    decoration: const InputDecoration(
                      labelText: 'Level (1–60)',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: _validateLevel,
                  ),
                  gap,
                  // Race comes first, as in the game's character creation:
                  // it decides which classes are allowed.
                  DropdownButtonFormField<Race>(
                    initialValue: _race,
                    decoration: const InputDecoration(
                      labelText: 'Race',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final r in Race.values)
                        DropdownMenuItem(value: r, child: Text(r.label)),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        _race = value;
                        // e.g. Dwarf Shaman -> Human: Shaman isn't allowed,
                        // so the class (and its roles) must be picked again.
                        final current = _wowClass;
                        if (current != null && !value.canBe(current)) {
                          _wowClass = null;
                          _roles.clear();
                        }
                      });
                    },
                  ),
                  gap,
                  DropdownButtonFormField<WowClass>(
                    // A new key when the race changes rebuilds the field, so
                    // a cleared class shows as empty.
                    key: ValueKey('class-${_race.name}'),
                    // Guard: a saved character from before these rules
                    // might hold a combo that's no longer in the list.
                    initialValue:
                        (_wowClass != null && _race.canBe(_wowClass!))
                            ? _wowClass
                            : null,
                    decoration: InputDecoration(
                      labelText: 'Class',
                      helperText: 'Classes a ${_race.label} can be',
                      border: const OutlineInputBorder(),
                    ),
                    items: [
                      for (final c in WowClass.values)
                        if (_race.canBe(c))
                          DropdownMenuItem(value: c, child: Text(c.label)),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        _wowClass = value;
                        // Drop roles the new class can't play.
                        _roles.removeWhere(
                            (r) => !value.possibleRoles.contains(r));
                      });
                    },
                    validator: (value) {
                      if (value == null) return 'Pick a class';
                      if (!_race.canBe(value)) {
                        return 'A ${_race.label} can’t be a ${value.label}';
                      }
                      return null;
                    },
                  ),
                  gap,
                  // A custom FormField so "pick at least one role" shows an
                  // error just like the text fields do.
                  FormField<Set<Role>>(
                    validator: (_) =>
                        _roles.isEmpty ? 'Pick at least one role' : null,
                    builder: (field) => InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Roles',
                        errorText: field.errorText,
                        border: const OutlineInputBorder(),
                      ),
                      child: Wrap(
                        spacing: 8,
                        children: [
                          for (final role in Role.values)
                            if (_wowClass?.possibleRoles.contains(role) ?? false)
                              FilterChip(
                                label: Text(role.label),
                                selected: _roles.contains(role),
                                onSelected: (selected) {
                                  setState(() => selected
                                      ? _roles.add(role)
                                      : _roles.remove(role));
                                  field.didChange(_roles);
                                },
                              ),
                        ],
                      ),
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Main character'),
                    subtitle: const Text('Turn off for alts'),
                    value: _isMain,
                    onChanged: (value) => setState(() => _isMain = value),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.save),
                    label: Text(_isEditing ? 'Save changes' : 'Add to roster'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

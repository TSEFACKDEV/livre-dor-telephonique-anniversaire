import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/models.dart';
import '../state/app_scope.dart';
import '../theme/app_theme.dart';
import 'buttons.dart';
import 'event_form.dart';
import 'paper.dart';

/// Ouvre l'éditeur d'événement (création d'un nouveau livre ou modification).
/// Retourne `true` si l'événement a été enregistré.
Future<bool?> showEventEditorSheet(
  BuildContext context, {
  BirthdayEvent? event,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.6),
    builder: (_) => _EventEditorSheet(event: event),
  );
}

class _EventEditorSheet extends StatefulWidget {
  const _EventEditorSheet({this.event});

  final BirthdayEvent? event;

  @override
  State<_EventEditorSheet> createState() => _EventEditorSheetState();
}

class _EventEditorSheetState extends State<_EventEditorSheet> {
  late final EventFormController _form;
  bool _saving = false;

  bool get _isEdit => widget.event != null;

  @override
  void initState() {
    super.initState();
    final event = widget.event;
    if (event != null) {
      _form = EventFormController(
        name: event.name,
        age: event.age?.toString() ?? '',
        hostMessage: event.hostMessage,
        date: event.date,
        themeId: event.themeId,
      );
    } else {
      final currentTheme =
          context.getInheritedWidgetOfExactType<AppThemeScope>()?.theme.id ??
              AppTheme.all.first.id;
      _form = EventFormController(themeId: currentTheme);
    }
  }

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.isValid) return;
    setState(() => _saving = true);
    final state = AppStateScope.read(context);
    FocusManager.instance.primaryFocus?.unfocus();
    await state.selectionHaptic();
    final event = widget.event;
    if (event != null) {
      final age = _form.parsedAge;
      await state.updateEvent(
        event.id,
        name: _form.nameController.text,
        age: age,
        clearAge: age == null,
        date: _form.date,
        themeId: _form.themeId,
        hostMessage: _form.messageController.text,
      );
    } else {
      await state.createEvent(
        name: _form.nameController.text,
        age: _form.parsedAge,
        date: _form.date,
        themeId: _form.themeId,
        hostMessage: _form.messageController.text,
      );
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final cream = AppTheme.cream;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.92;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 560, maxHeight: maxHeight),
            child: Container(
              margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              decoration: BoxDecoration(
                color: theme.bgTop,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: cream.withValues(alpha: 0.12)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.4),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cream.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 12, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _isEdit
                                ? 'Modifier l\'événement'
                                : 'Nouveau livre d\'or',
                            style: AppText.display(
                              24,
                              weight: 750,
                              color: cream,
                              height: 1.1,
                            ),
                          ),
                        ),
                        CircleIconButton(
                          icon: LucideIcons.x,
                          iconSize: 18,
                          size: 40,
                          onTap: () => Navigator.of(context).pop(),
                          semanticLabel: 'Fermer',
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      child: PaperCard(
                        color: AppTheme.cream,
                        radius: 24,
                        padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
                        child: EventFormFields(
                          controller: _form,
                          onChanged: () => setState(() {}),
                          onThemeChanged: (id) {
                            // Aperçu en direct lors de la modification d'un livre.
                            final event = widget.event;
                            if (event != null) {
                              AppStateScope.read(context).setTheme(id);
                            }
                            setState(() {});
                          },
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                    child: PrimaryButton(
                      label: _isEdit
                          ? 'Enregistrer les modifications'
                          : 'Ouvrir ce livre d\'or',
                      icon: _isEdit
                          ? LucideIcons.check
                          : LucideIcons.sparkles,
                      enabled: _form.isValid,
                      loading: _saving,
                      onTap: _save,
                    ),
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

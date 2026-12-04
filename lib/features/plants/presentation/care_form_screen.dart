import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/sprout_theme.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/ios_picker_sheet.dart';
import '../../../core/widgets/ios_delete_dialog.dart';
import '../../../core/widgets/sprout_button.dart';
import '../domain/plant.dart';
import '../state/plants_model.dart';

String careDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';

class CareFormScreen extends StatefulWidget {
  const CareFormScreen({super.key, required this.plantId, this.log});
  final String plantId;
  final CareLog? log;
  @override
  State<CareFormScreen> createState() => _CareFormScreenState();
}

class _CareFormScreenState extends State<CareFormScreen> {
  late DateTime _date;
  late bool _completed;
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _date = widget.log?.date ?? day(context.read<PlantsModel>().clock());
    _completed = widget.log?.completed ?? false;
  }

  Future<void> _save({bool delete = false}) async {
    if (_busy) return;
    final model = context.read<PlantsModel>();
    if (!delete && _completed && day(_date).isAfter(day(model.clock()))) {
      setState(() => _error = 'A completed watering cannot be in the future.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final saved = delete
        ? await model.deleteLog(widget.log!.id)
        : await model.saveLog(
            CareLog(
              id: widget.log?.id ?? model.newId(),
              plantId: widget.plantId,
              date: day(_date),
              completed: _completed,
            ),
          );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() {
        _busy = false;
        _error = 'Unable to save. Check for another completed watering on this date, then retry.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      backgroundColor: SproutColors.home,
      body: SafeArea(
        child: Column(
          children: [
            PageHeader(
              title: widget.log == null ? 'Plan Watering' : 'Edit Watering',
              backEnabled: !_busy,
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    'Watering',
                    style: sproutText(24, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 24),
                  CupertinoFormSection.insetGrouped(
                    margin: EdgeInsets.zero,
                    backgroundColor: Colors.transparent,
                    children: [
                      CupertinoFormRow(
                        prefix: Text('Date', style: sproutText(16)),
                        child: CupertinoButton(
                          key: const ValueKey('watering-date'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          color: SproutColors.softGreen,
                          borderRadius: BorderRadius.circular(8),
                          onPressed: _busy
                              ? null
                              : () async {
                                  final date = await pickWateringDate(
                                    context,
                                    _date,
                                  );
                                  if (date != null && mounted) {
                                    setState(() => _date = date);
                                  }
                                },
                          child: Text(
                            careDate(_date),
                            style: sproutText(
                              15,
                              weight: FontWeight.w500,
                              color: SproutColors.green,
                            ),
                          ),
                        ),
                      ),
                      CupertinoFormRow(
                        prefix: Text('Completed', style: sproutText(16)),
                        helper: Text(
                          _completed ? 'Watered' : 'Planned',
                          style: sproutText(13, color: SproutColors.muted),
                        ),
                        child: CupertinoSwitch(
                          key: const ValueKey('watering-completed'),
                          activeTrackColor: SproutColors.green,
                          value: _completed,
                          onChanged: _busy
                              ? null
                              : (v) => setState(() => _completed = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (_error != null)
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                  SproutButton(
                    label: 'Save Watering',
                    loading: _busy,
                    onPressed: _save,
                  ),
                  if (widget.log != null)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              final confirmed = await confirmDeletion(
                                context,
                                title: 'Delete Watering?',
                              );
                              if (confirmed == true && mounted) {
                                await _save(delete: true);
                              }
                            },
                      child: const Text(
                        'Delete Watering',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

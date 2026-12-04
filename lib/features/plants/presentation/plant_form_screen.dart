import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/sprout_theme.dart';
import '../../../core/widgets/sprout_icon.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/ios_picker_sheet.dart';
import '../../../core/widgets/ios_delete_dialog.dart';
import '../../../core/widgets/sprout_button.dart';
import '../domain/plant.dart';
import '../state/plants_model.dart';
import '../state/plant_form_model.dart';
import 'plant_photo.dart';

class PlantFormScreen extends StatefulWidget {
  const PlantFormScreen({super.key, this.plant});
  final Plant? plant;
  @override
  State<PlantFormScreen> createState() => _PlantFormScreenState();
}

class _PlantFormScreenState extends State<PlantFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.plant?.name);
  late final _species = TextEditingController(text: widget.plant?.species);
  late int _interval = widget.plant?.interval ?? 7;
  late final _rules = TextEditingController(text: widget.plant?.rules);
  late final PlantFormModel _model;
  bool get _busy => _model.busy;
  String? get _error => _model.error;
  String? get _photo => _model.photo;

  @override
  void initState() {
    super.initState();
    _model = PlantFormModel(
      context.read<PlantsModel>(),
      plantId: widget.plant?.id,
      photo: widget.plant?.photo,
    );
  }

  @override
  void dispose() {
    for (final c in [_name, _species, _rules]) {
      c.dispose();
    }
    _model.dispose();
    super.dispose();
  }

  Future<void> _photoPicker() async {
    FocusScope.of(context).unfocus();
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Choose Plant Photo',
                  style: sproutText(22, weight: FontWeight.w700),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final asset in plantPhotos)
                      SizedBox(
                        width: 130,
                        child: InkWell(
                          onTap: () => Navigator.pop(context, asset),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Semantics(
                              label: asset
                                  .split('/')
                                  .last
                                  .replaceAll('.png', ''),
                              button: true,
                              child: PlantPhoto(photo: asset, height: 100),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                TextButton.icon(
                  onPressed: () => Navigator.pop(context, 'gallery'),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Choose from Gallery'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, 'remove'),
                  child: const Text('Remove Photo'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    if (selected != 'gallery') {
      _model.selectPhoto(selected == 'remove' ? null : selected);
      return;
    }
    await _model.chooseGalleryPhoto(() async {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        requestFullMetadata: false,
      );
      return file?.path;
    });
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final saved = await _model.save(
      name: _name.text,
      species: _species.text,
      interval: _interval,
      rules: _rules.text,
    );
    if (mounted && saved) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final confirm = await confirmDeletion(
      context,
      title: 'Delete Plant?',
      message: 'This will also delete its watering history.',
    );
    if (confirm != true || !mounted) return;
    final saved = await _model.delete();
    if (mounted && saved) Navigator.pop(context);
  }

  Widget _field(
    String label,
    String hint,
    TextEditingController c, {
    bool optional = false,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: sproutText(
            13,
            weight: FontWeight.w600,
            color: SproutColors.muted,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: c,
          enabled: !_busy,
          maxLines: lines,
          keyboardType: lines > 1
              ? TextInputType.multiline
              : TextInputType.text,
          style: sproutText(16),
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (value) {
            if (optional) return null;
            return value == null || value.trim().isEmpty
                ? 'Enter ${label.toLowerCase()}.'
                : null;
          },
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: sproutText(16, color: SproutColors.muted),
            filled: true,
            fillColor: SproutColors.input,
            contentPadding: const EdgeInsets.all(16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: SproutColors.border),
            ),
          ),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: _model,
    child: Consumer<PlantFormModel>(
      builder: (context, model, child) => _buildForm(context),
    ),
  );

  Widget _buildForm(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      backgroundColor: SproutColors.home,
      body: SafeArea(
        child: Column(
          children: [
            PageHeader(
              title: widget.plant == null ? 'New Plant' : 'Edit Plant',
              backEnabled: !_busy,
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          InkWell(
                            onTap: _busy ? null : _photoPicker,
                            borderRadius: BorderRadius.circular(24),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: _photo != null
                                  ? PlantPhoto(photo: _photo)
                                  : Container(
                                      height: 200,
                                      color: SproutColors.border,
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const CircleAvatar(
                                            radius: 28,
                                            backgroundColor: Colors.white,
                                            child: SproutIcon('plant-camera'),
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            'Upload Plant Photo',
                                            style: sproutText(
                                              15,
                                              weight: FontWeight.w600,
                                            ),
                                          ),
                                          Text(
                                            'JPEG or PNG up to 10MB',
                                            style: sproutText(
                                              12,
                                              color: SproutColors.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                          ),
                          if (_photo != null)
                            TextButton(
                              onPressed: _busy ? null : _photoPicker,
                              child: const Text('Change Photo'),
                            ),
                          const SizedBox(height: 24),
                          _field('Plant Name', 'e.g. Fiddle Leaf Fig', _name),
                          _field('Species', 'e.g. Ficus lyrata', _species),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'WATERING FREQUENCY',
                                  style: sproutText(
                                    13,
                                    weight: FontWeight.w600,
                                    color: SproutColors.muted,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                CupertinoButton(
                                  key: const ValueKey('watering-interval'),
                                  padding: EdgeInsets.zero,
                                  onPressed: _busy
                                      ? null
                                      : () async {
                                          FocusScope.of(context).unfocus();
                                          final value =
                                              await pickWateringInterval(
                                                context,
                                                _interval,
                                              );
                                          if (value != null && mounted) {
                                            setState(() => _interval = value);
                                          }
                                        },
                                  child: Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: SproutColors.input,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: SproutColors.border,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'Every $_interval ${_interval == 1 ? 'day' : 'days'}',
                                            style: sproutText(16),
                                          ),
                                        ),
                                        const Icon(
                                          CupertinoIcons.chevron_down,
                                          size: 16,
                                          color: SproutColors.muted,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _field(
                            'Care Rules',
                            'e.g. Keep in indirect light',
                            _rules,
                            optional: true,
                            lines: 3,
                          ),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Text(
                                _error!,
                                style: const TextStyle(color: Colors.red),
                              ),
                            ),
                          SproutButton(
                            label: widget.plant == null
                                ? 'Save Plant'
                                : 'Save Changes',
                            onPressed: _save,
                            loading: _busy,
                          ),
                          if (widget.plant != null)
                            TextButton(
                              onPressed: _busy ? null : _delete,
                              child: const Text(
                                'Delete Plant',
                                style: TextStyle(color: Colors.red),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

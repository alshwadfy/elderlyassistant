import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../domain/entities/family_portal_models.dart';
import '../cubit/family_cubits.dart';
import 'family_portal_header.dart';

/// Edit Senior Medical Card (`223:4930` `تعديل البطاقة الطبية للوالد`)
class EditSeniorMedicalCardScreen extends StatefulWidget {
  const EditSeniorMedicalCardScreen({super.key, required this.profile});

  final SeniorMedicalProfile profile;

  @override
  State<EditSeniorMedicalCardScreen> createState() =>
      _EditSeniorMedicalCardScreenState();
}

class _EditSeniorMedicalCardScreenState
    extends State<EditSeniorMedicalCardScreen> {
  final TapThrottle _throttle = TapThrottle();
  static const List<String> _bloodTypes = ['O+', 'O-', 'A+', 'A-', 'B+', 'AB+'];

  late String _bloodType;
  late final TextEditingController _allergiesCtrl;
  late final TextEditingController _chronicCtrl;
  late final TextEditingController _doctorNameCtrl;
  late final TextEditingController _doctorPhoneCtrl;
  late final TextEditingController _notesCtrl;

  @override
  void initState() {
    super.initState();
    _bloodType = _bloodTypes.contains(widget.profile.bloodType)
        ? widget.profile.bloodType
        : 'O+';
    _allergiesCtrl = TextEditingController(
      text: widget.profile.allergies.join('، '),
    );
    _chronicCtrl = TextEditingController(
      text: widget.profile.chronicConditions.join('، '),
    );
    _doctorNameCtrl = TextEditingController(text: widget.profile.doctorName);
    _doctorPhoneCtrl = TextEditingController(text: widget.profile.doctorPhone);
    _notesCtrl = TextEditingController(text: widget.profile.emergencyNotes);
  }

  @override
  void dispose() {
    _allergiesCtrl.dispose();
    _chronicCtrl.dispose();
    _doctorNameCtrl.dispose();
    _doctorPhoneCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  List<String> _splitTags(String raw) {
    return raw
        .split(RegExp(r'[,،\n]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
  }

  void _save() {
    _throttle.run(() {
      VibrationService.of(context).confirm();
      final caregiverName = context.read<AuthCubit>().state.userName;
      final updated = widget.profile.copyWith(
        bloodType: _bloodType,
        allergies: _splitTags(_allergiesCtrl.text),
        chronicConditions: _splitTags(_chronicCtrl.text),
        doctorName: _doctorNameCtrl.text.trim(),
        doctorPhone: _doctorPhoneCtrl.text.trim(),
        emergencyNotes: _notesCtrl.text.trim(),
        updatedAtAr: 'آخر تحديث: الآن · بواسطة $caregiverName',
        updatedAtEn: 'Last updated: Just now · by $caregiverName',
      );
      context.read<SeniorMedicalCardCubit>().updateProfile(updated);
      Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.famEditMedicalCardTitle,
            subtitle: l10n.famMedicalCardTitle,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              child: RafiqFrostedCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.famBloodTypeLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final bt in _bloodTypes)
                          ChoiceChip(
                            label: Text(
                              bt,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: _bloodType == bt
                                    ? Colors.white
                                    : c.textPrimary,
                              ),
                            ),
                            selected: _bloodType == bt,
                            selectedColor: c.emergency,
                            showCheckmark: false,
                            onSelected: (_) {
                              VibrationService.of(context).tap();
                              setState(() => _bloodType = bt);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.famAllergiesLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(controller: _allergiesCtrl),
                    const SizedBox(height: 14),
                    Text(
                      l10n.famChronicLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(controller: _chronicCtrl),
                    const SizedBox(height: 14),
                    Text(
                      l10n.famTreatingDoctorLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(controller: _doctorNameCtrl),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _doctorPhoneCtrl,
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.famVisitNotesLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(controller: _notesCtrl, maxLines: 2),
                    const SizedBox(height: 18),
                    RafiqGradientButton(
                      label: l10n.famSaveMedicalCardBtn,
                      icon: Icons.check_circle_outline_rounded,
                      onPressed: _save,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

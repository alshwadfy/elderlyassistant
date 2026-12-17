import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/rafiq_sky_header.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../domain/entities/emergency_contact_entity.dart';
import '../cubit/family_cubits.dart';
import 'family_portal_header.dart';

class AddEditContactScreen extends StatefulWidget {
  const AddEditContactScreen({super.key, this.existingContact});

  final EmergencyContactEntity? existingContact;

  @override
  State<AddEditContactScreen> createState() => _AddEditContactScreenState();
}

class _AddEditContactScreenState extends State<AddEditContactScreen> {
  final TapThrottle _throttle = TapThrottle();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late String _selectedRelation;
  late bool _isEmergencyContact;

  static const List<String> _relations = [
    'الابنة',
    'الابن',
    'الزوجة / الزوج',
    'الأخت / الأخ',
    'الجارة / الجار',
    'مقدم رعاية',
  ];

  @override
  void initState() {
    super.initState();
    final existing = widget.existingContact;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _phoneController = TextEditingController(
      text: existing?.phone ?? '+20 10 ',
    );
    _selectedRelation =
        existing != null && _relations.contains(existing.relation)
        ? existing.relation
        : _relations.first;
    _isEmergencyContact = existing?.isEmergencyContact ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _save() {
    _throttle.run(() {
      final l10n = context.l10n;
      final name = _nameController.text.trim();
      final phone = _phoneController.text.trim();
      if (name.isEmpty) {
        VibrationService.of(context).warning();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.errNameRequired)));
        return;
      }
      if (!Validators.isValidPhone(phone)) {
        VibrationService.of(context).warning();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.errPhoneInvalid)));
        return;
      }

      VibrationService.of(context).confirm();
      final cubit = context.read<FamilyContactsCubit>();
      if (widget.existingContact != null) {
        cubit.updateContact(
          widget.existingContact!.copyWith(
            name: name,
            phone: phone,
            relation: _selectedRelation,
            isEmergencyContact: _isEmergencyContact,
          ),
        );
      } else {
        cubit.addContact(
          name: name,
          relation: _selectedRelation,
          phone: phone,
          isEmergencyContact: _isEmergencyContact,
        );
      }
      Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final isEditing = widget.existingContact != null;
    final isFamilyRole = context.select<AuthCubit, bool>(
      (b) => b.state.role == UserRole.family,
    );

    return RafiqMeshScaffold(
      body: Column(
        children: [
          if (isFamilyRole)
            FamilyPortalHeader(
              title: isEditing ? l10n.editBtn : l10n.addContactBtn,
              subtitle: l10n.elderFamilySub,
              onBack: () => Navigator.of(context).maybePop(),
            )
          else
            RafiqSkyHeader(
              title: isEditing ? l10n.editBtn : l10n.addContactBtn,
              subtitle: l10n.elderFamilySub,
              onBack: () => Navigator.of(context).maybePop(),
              backLabel: l10n.back,
            ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: c.cardBorder, width: c.borderWidth),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.fullNameLabel,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        hintText: l10n.fullNameHint,
                        prefixIcon: const Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.phoneLabel,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        hintText: l10n.phoneHint,
                        prefixIcon: const Icon(Icons.phone_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.relationLabel,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedRelation,
                      items: _relations
                          .map(
                            (r) => DropdownMenuItem(value: r, child: Text(r)),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedRelation = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Material(
                      type: MaterialType.transparency,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _isEmergencyContact,
                        activeThumbColor: Colors.white,
                        activeTrackColor: c.primary,
                        onChanged: (val) =>
                            setState(() => _isEmergencyContact = val),
                        title: Text(
                          l10n.emergencyContactToggle,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        subtitle: Text(l10n.emergencyContactToggleSub),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: _save,
                        style: ElevatedButton.styleFrom(
                          shape: const StadiumBorder(),
                        ),
                        child: Text(l10n.saveContactBtn),
                      ),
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

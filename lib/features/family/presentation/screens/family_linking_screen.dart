import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/services/vibration_service.dart';
import '../../../../core/theme/rafiq_colors.dart';
import '../../../../core/widgets/rafiq_frosted_widgets.dart';
import '../../../../core/widgets/safe_tap.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../domain/entities/caregiver_request_entity.dart';
import '../cubit/family_cubits.dart';
import 'family_portal_header.dart';

/// Family Account Linking (`223:4176` `ربط حساب الوالد`):
/// - Enter elder's pairing code (`RFQ-4829`) or phone number (`01001234567`)
/// - Select caregiver relation (`الابنة | الابن | الزوجة / الزوج | مقدم رعاية`)
/// - Submits real `CaregiverRequestEntity` to `CaregiverRequestsCubit` so Elder can approve!
class FamilyLinkingScreen extends StatefulWidget {
  const FamilyLinkingScreen({super.key});

  @override
  State<FamilyLinkingScreen> createState() => _FamilyLinkingScreenState();
}

class _FamilyLinkingScreenState extends State<FamilyLinkingScreen> {
  final TapThrottle _throttle = TapThrottle();
  final TextEditingController _codeOrPhoneCtrl = TextEditingController(
    text: 'RFQ-4829',
  );
  String _relation = 'الابنة';

  static const List<String> _relations = [
    'الابنة',
    'الابن',
    'الزوجة / الزوج',
    'الأخت / الأخ',
    'مقدم رعاية',
  ];

  @override
  void dispose() {
    _codeOrPhoneCtrl.dispose();
    super.dispose();
  }

  void _submitRequest() {
    _throttle.run(() {
      final l10n = context.l10n;
      final input = _codeOrPhoneCtrl.text.trim();
      if (input.length < 4) {
        VibrationService.of(context).warning();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.errPhoneInvalid)));
        return;
      }

      VibrationService.of(context).confirm();
      final auth = context.read<AuthCubit>().state;
      context.read<CaregiverRequestsCubit>().submitLinkRequest(
        elderCodeOrPhone: input,
        caregiverName: auth.userName,
        role: _relation,
        phone: auth.userPhone,
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.famLinkSentBanner)));
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rafiqColors;
    final l10n = context.l10n;
    final requests = context.watch<CaregiverRequestsCubit>().state;

    return RafiqMeshScaffold(
      body: Column(
        children: [
          FamilyPortalHeader(
            title: l10n.famLinkTitle,
            subtitle: l10n.famLinkSub,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RafiqFrostedCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.famLinkCodeLabel,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _codeOrPhoneCtrl,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.qr_code_rounded),
                            hintText: 'RFQ-4829 / 01001234567',
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          l10n.relationLabel,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          initialValue: _relation,
                          items: _relations
                              .map(
                                (r) =>
                                    DropdownMenuItem(value: r, child: Text(r)),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _relation = val);
                            }
                          },
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: c.primaryContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.verified_user_outlined,
                                color: c.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  l10n.consentPrivacyNote,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        RafiqGradientButton(
                          label: l10n.famSendLinkBtn,
                          icon: Icons.link_rounded,
                          onPressed: _submitRequest,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.isArabic
                        ? 'طلبات الربط الحالية'
                        : 'Current Link Requests',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final req in requests)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: RafiqFrostedCard(
                        padding: const EdgeInsets.all(14),
                        borderRadius: 18,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${req.caregiverName} (${req.role})',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    l10n.digits(req.phone),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    req.status ==
                                        CaregiverRequestStatus.approved
                                    ? c.successSurface
                                    : (req.isPending
                                          ? c.warningSurface
                                          : c.emergencySurface),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                req.status == CaregiverRequestStatus.approved
                                    ? l10n.approvedTag
                                    : (req.isPending
                                          ? (l10n.isArabic
                                                ? 'بانتظار الموافقة'
                                                : 'Pending')
                                          : l10n.declinedTag),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      req.status ==
                                          CaregiverRequestStatus.approved
                                      ? c.success
                                      : (req.isPending
                                            ? c.warning
                                            : c.emergency),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

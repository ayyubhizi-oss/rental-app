// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/material.dart';

import '../../translation/App Strings.dart';
// ─── Design Tokens ────────────────────────────────────────────────────────────
const _kPrimary = kPrimary;
const _kTeal    = kTeal;

// ─── Edit Profile Dialog ──────────────────────────────────────────────────────

class EditProfileDialog extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController phoneController;
  final Future<void> Function(String name, String phone) onSave;
  final VoidCallback onError;

  const EditProfileDialog({
    Key? key,
    required this.nameController,
    required this.phoneController,
    required this.onSave,
    required this.onError,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: kTransparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: _DialogShell(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DialogHeader(
              icon: Icons.edit_rounded,
              title: AppStrings.s("edit_profile"),
              subtitle: AppStrings.s("update_your_personal_information"),
            ),
            const SizedBox(height: 28),
            _DialogTextField(
              controller: nameController,
              label: AppStrings.s("full_name"),
              hint: AppStrings.s("enter_your_name"),
              icon: Icons.person_outline_rounded,
            ),
            const SizedBox(height: 16),
            _DialogTextField(
              controller: phoneController,
              label: AppStrings.s("phone_number"),
              hint: AppStrings.s("1_555_000_0000"),
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 28),
            _DialogActions(
              onCancel: () => Navigator.pop(context, false),
              onConfirm: () async {
                try {
                  await onSave(
                    nameController.text.trim(),
                    phoneController.text.trim(),
                  );
                  if (context.mounted) Navigator.pop(context, true);
                } catch (_) {
                  onError();
                }
              },
              confirmLabel: 'Save Changes',
              confirmIcon: Icons.check_rounded,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Logout Dialog ────────────────────────────────────────────────────────────

class LogoutDialog extends StatelessWidget {
  const LogoutDialog({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: kTransparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
      child: _DialogShell(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _IconCircle(
              icon: Icons.logout_rounded,
              color: kRed400,
              backgroundColor: kRed50,
            ),
            const SizedBox(height: 20),
            Text(AppStrings.s("sign_out"),
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: kColorFF1B2838,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 10),
            Text(AppStrings.s("you_ll_need_to_sign_in_again_to_access_you"),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: kGrey500,
                height: 1.6,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 28),
            _DialogActions(
              onCancel: () => Navigator.pop(context, false),
              onConfirm: () => Navigator.pop(context, true),
              confirmLabel: 'Sign Out',
              confirmIcon: Icons.logout_rounded,
              destructive: true,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── About Dialog ─────────────────────────────────────────────────────────────

class AboutAppDialog extends StatelessWidget {
  const AboutAppDialog({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: kTransparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
      child: _DialogShell(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Gradient icon
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_kPrimary, _kTeal],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: _kPrimary.withOpacity(0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(Icons.home_work_rounded,
                  size: 36, color: kWhite),
            ),
            const SizedBox(height: 20),
            ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                colors: [_kPrimary, _kTeal],
              ).createShader(bounds),
              child: Text(AppStrings.s("rental_app"),
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: kWhite,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: _kPrimary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(AppStrings.s("version_1_0_0"),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _kPrimary.withOpacity(0.8),
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(AppStrings.s("your_trusted_platform_for_finding_nand_lis"),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: kGrey500,
                height: 1.7,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                        color: _kPrimary.withOpacity(0.2), width: 1.5),
                  ),
                  foregroundColor: _kPrimary,
                ),
                child: Text(AppStrings.s("got_it"),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Shared Private Widgets ───────────────────────────────────────────────────

/// White card shell with shadow for all dialogs
class _DialogShell extends StatelessWidget {
  final Widget child;

  const _DialogShell({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: kBlack.withOpacity(0.12),
            blurRadius: 40,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Icon + title + subtitle header used in edit profile dialog
class _DialogHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _DialogHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_kPrimary, _kTeal],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: _kPrimary.withOpacity(0.3),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(icon, color: kWhite, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: kColorFF1B2838,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: kGrey500,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Centered circle icon — used in logout/about
class _IconCircle extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color backgroundColor;

  const _IconCircle({
    required this.icon,
    required this.color,
    required this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: backgroundColor, shape: BoxShape.circle),
      child: Icon(icon, color: color, size: 36),
    );
  }
}

/// Cancel + confirm button row
class _DialogActions extends StatelessWidget {
  final VoidCallback onCancel;
  final VoidCallback onConfirm;
  final String confirmLabel;
  final IconData confirmIcon;
  final bool destructive;

  const _DialogActions({
    required this.onCancel,
    required this.onConfirm,
    required this.confirmLabel,
    required this.confirmIcon,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextButton(
            onPressed: onCancel,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: kGrey200, width: 1.5),
              ),
              foregroundColor: kGrey600,
            ),
            child: Text(AppStrings.s("cancel"),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: destructive
              ? ElevatedButton.icon(
            onPressed: onConfirm,
            icon: Icon(confirmIcon, size: 18),
            label: Text(confirmLabel),
            style: ElevatedButton.styleFrom(
              backgroundColor: kRed400,
              foregroundColor: kWhite,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              elevation: 0,
              textStyle: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w700),
            ),
          )
              : _GradientButton(
            onTap: onConfirm,
            label: confirmLabel,
            icon: confirmIcon,
          ),
        ),
      ],
    );
  }
}

/// Gradient confirm button
class _GradientButton extends StatelessWidget {
  final VoidCallback onTap;
  final String label;
  final IconData icon;

  const _GradientButton({
    required this.onTap,
    required this.label,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [_kPrimary, _kTeal],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: _kPrimary.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: kTransparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: kWhite, size: 18),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: kWhite,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Styled text field used inside dialogs
class _DialogTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final TextInputType? keyboardType;

  const _DialogTextField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: kColorFF1B2838,
              letterSpacing: 0.4,
            ),
          ),
        ),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: kColorFF1B2838,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              color: kGrey400,
              fontWeight: FontWeight.w500,
              fontSize: 14,
            ),
            prefixIcon: Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _kPrimary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: _kPrimary, size: 18),
            ),
            filled: true,
            fillColor: kBg,
            contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide:
              BorderSide(color: kGrey200, width: 1.5),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide:
              const BorderSide(color: _kPrimary, width: 1.8),
            ),
          ),
        ),
      ],
    );
  }
}
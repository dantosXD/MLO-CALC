import 'package:flutter/material.dart';
import 'package:loan_ranger/src/features/help/presentation/screens/help_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';

class InfoDialog extends StatelessWidget {
  const InfoDialog({super.key});

  static void show(BuildContext context) {
    showDialog(context: context, builder: (context) => const InfoDialog());
  }

  Future<String> _resolveVersionLabel() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.isNotEmpty) {
        return 'Version ${info.version}';
      }
    } catch (_) {}
    return 'Version 1.0.1';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              'assets/images/app_logo.png',
              width: 34,
              height: 34,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          const SizedBox(width: 10),
          const Flexible(child: Text('How to Use')),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildInfoSection(
              context,
              'Standard Calculator',
              'Enter 3 of the 4 main variables (Price/Loan Amount, Rate, Term, Payment) and the 4th will be calculated automatically.',
            ),
            _buildInfoSection(
              context,
              'PITI Factors',
              'Enter Tax, Insurance, and HOA (Monthly Expenses) to see the full monthly payment (PITI).',
            ),
            _buildInfoSection(
              context,
              'Voice Assistant',
              'Tap the microphone to ask questions like "Payment for 400k at 6.5%" or "Amortization for 300k".',
            ),
            const SizedBox(height: 8),
            const Divider(),
            const SizedBox(height: 8),
            FutureBuilder<String>(
              future: _resolveVersionLabel(),
              initialData: 'Version 1.0.1',
              builder: (context, snapshot) {
                return Text(
                  snapshot.data ?? 'Version 1.0.1',
                  style: Theme.of(context).textTheme.bodySmall,
                );
              },
            ),
          ],
        ),
      ),
      actions: [
        FilledButton.tonal(
          onPressed: () {
            Navigator.of(context).pop();
            Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const HelpScreen()));
          },
          child: const Text('Open Full Guide & FAQs'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Got it'),
        ),
      ],
    );
  }

  Widget _buildInfoSection(BuildContext context, String title, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 4),
          Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

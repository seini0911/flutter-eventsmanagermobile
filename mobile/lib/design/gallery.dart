import 'package:flutter/material.dart';

import 'components.dart';
import 'motion.dart';
import 'theme.dart';
import 'tokens.g.dart';

/// Every design-system piece on one screen, for review in light and dark.
class DesignGalleryPage extends StatefulWidget {
  const DesignGalleryPage({super.key});

  @override
  State<DesignGalleryPage> createState() => _DesignGalleryPageState();
}

class _DesignGalleryPageState extends State<DesignGalleryPage> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    Widget section(String title, List<Widget> children, int i) => RiseIn(
          delay: Duration(milliseconds: 60 * i),
          child: Padding(
            padding: const EdgeInsets.only(bottom: JosentTokens.space2xl),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: t.titleLarge),
              const SizedBox(height: JosentTokens.spaceMd),
              ...children,
            ]),
          ),
        );
    final swatches = <(String, Color)>[
      ('primary', context.colors.primary),
      ('container', context.colors.primaryContainer),
      ('gold', context.josent.gold),
      ('success', context.josent.success),
      ('danger', context.josent.danger),
      ('surface', context.colors.surface),
      ('ink', context.colors.onSurface),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Design system')),
      body: ListView(
        padding: const EdgeInsets.all(JosentTokens.spaceLg),
        children: [
          section('Couleurs', [
            Wrap(spacing: JosentTokens.spaceSm, runSpacing: JosentTokens.spaceSm, children: [
              for (final (name, color) in swatches)
                Column(children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(JosentTokens.radiusMd),
                      border: Border.all(color: context.colors.outline),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(name, style: t.labelSmall),
                ]),
            ]),
          ], 0),
          section('Typographie', [
            Text('Vos événements', style: t.displaySmall),
            Text('Titre de section', style: t.headlineSmall),
            Text('Texte courant : invitations, salles et paiements, même en 3G.', style: t.bodyLarge),
            Text('Légende · 14 février 2027', style: t.bodySmall?.copyWith(color: context.josent.inkMuted)),
          ], 1),
          section('Boutons', [
            JosentButton(
              label: 'Recevoir le code',
              expand: true,
              loading: _loading,
              onPressed: () {
                setState(() => _loading = true);
                Future.delayed(const Duration(seconds: 2), () {
                  if (mounted) setState(() => _loading = false);
                });
              },
            ),
            const SizedBox(height: JosentTokens.spaceMd),
            Wrap(spacing: JosentTokens.spaceSm, runSpacing: JosentTokens.spaceSm, children: [
              JosentButton(label: 'Payer', kind: JosentButtonKind.gold, icon: Icons.phone_android, onPressed: () {}),
              JosentButton(label: 'Annuler', kind: JosentButtonKind.secondary, onPressed: () {}),
              JosentButton(label: 'Plus tard', kind: JosentButtonKind.ghost, onPressed: () {}),
              const JosentButton(label: 'Indisponible', onPressed: null),
            ]),
          ], 2),
          section('Champs', const [
            JosentTextField(label: 'Numéro de téléphone', prefix: '+237 ', hint: '6 90 00 00 01', keyboardType: TextInputType.phone),
            SizedBox(height: JosentTokens.spaceMd),
            JosentTextField(label: 'Code', hint: '••••••', error: 'Code incorrect ou expiré.'),
          ], 3),
          section('Cartes et statuts', [
            JosentCard(
              onTap: () {},
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('Salle des fêtes de Bonanjo', style: t.titleMedium)),
                  const StatusPill('En vérification', tone: PillTone.warning),
                ]),
                const SizedBox(height: JosentTokens.spaceSm),
                Text('14 février 2027 · 300 invités', style: t.bodyMedium?.copyWith(color: context.josent.inkMuted)),
              ]),
            ),
            const SizedBox(height: JosentTokens.spaceMd),
            const Wrap(spacing: JosentTokens.spaceSm, runSpacing: JosentTokens.spaceSm, children: [
              StatusPill('Brouillon'),
              StatusPill('Publié', tone: PillTone.primary),
              StatusPill('Payé', tone: PillTone.success),
              StatusPill('Refusé', tone: PillTone.danger),
            ]),
          ], 4),
          section('Chargement', const [
            Skeleton(height: 20, width: 220),
            SizedBox(height: JosentTokens.spaceSm),
            Skeleton(height: 14),
            SizedBox(height: JosentTokens.spaceSm),
            Skeleton(height: 14, width: 160),
          ], 5),
          section('État vide', [
            EmptyState(
              icon: Icons.celebration_outlined,
              title: 'Aucun événement pour le moment',
              message: 'Créez votre premier événement et invitez vos proches.',
              action: JosentButton(label: 'Créer un événement', onPressed: () {}),
            ),
          ], 6),
        ],
      ),
    );
  }
}

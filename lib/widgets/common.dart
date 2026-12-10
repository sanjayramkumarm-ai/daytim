import 'package:flutter/material.dart';
import '../theme.dart';

class DTCard extends StatelessWidget {
  final Widget child;
  final Color? color;
  final EdgeInsets padding;
  const DTCard({super.key, required this.child, this.color, this.padding = const EdgeInsets.all(18)});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? p.card,
        borderRadius: BorderRadius.circular(24),
        border: color == null ? Border.all(color: p.border) : null,
      ),
      child: child,
    );
  }
}

class PageHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  const PageHeader(this.title, this.subtitle, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: serif(context, size: 32)),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(color: Palette.of(context).muted)),
        ]),
      );
}

class EmptyNote extends StatelessWidget {
  final String text;
  const EmptyNote(this.text, {super.key});
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text(text, style: TextStyle(color: Palette.of(context).muted)));
}

class PillButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const PillButton(this.label, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(backgroundColor: DT.accent, foregroundColor: Colors.white, shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12)),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      );
}

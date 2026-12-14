import 'package:material_ui/material_ui.dart';

class CityCallsWordmark extends StatelessWidget {
  const CityCallsWordmark({
    super.key,
    this.height = 30,
    this.onLightBackground = false,
  });

  final double height;
  final bool onLightBackground;

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(
      'assets/images/logo.png',
      width: height * (668 / 190),
      height: height,
      fit: BoxFit.contain,
      semanticLabel: 'CityCalls',
    );
    if (!onLightBackground) return logo;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF0B0B0B),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: logo,
      ),
    );
  }
}

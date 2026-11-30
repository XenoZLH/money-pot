import 'package:material_ui/material_ui.dart';

const ink = Color(0xff1d322a);
const green = Color(0xff22694e);
const muted = Color(0xff5c6e64);
const paper = Color(0xfff4f5ef);
const line = Color(0xffdce3d9);
const mint = Color(0xffdfeedc);
const seriesColors = [
  Color(0xff36785c),
  Color(0xffc89c4d),
  Color(0xff708da8),
  Color(0xffaa7a70),
  Color(0xff899c67),
];
const sectionTitle = TextStyle(
  color: ink,
  fontSize: 19,
  fontWeight: FontWeight.w700,
);
const smallLabel = TextStyle(color: muted, fontSize: 13);
const numberStyle = TextStyle(
  color: ink,
  fontWeight: FontWeight.w600,
  fontFeatures: [FontFeature.tabularFigures()],
);

class BookPanel extends StatelessWidget {
  const BookPanel({super.key, required this.child, this.title, this.action});
  final Widget child;
  final String? title;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: line),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Row(
              children: [
                Expanded(child: Text(title!, style: sectionTitle)),
                if (action != null) action!,
              ],
            ),
            const SizedBox(height: 16),
          ],
          child,
        ],
      ),
    ),
  );
}

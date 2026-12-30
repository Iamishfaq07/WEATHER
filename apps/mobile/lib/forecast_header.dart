import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';

/// The place, one menu, and the only line stating the source and age.
class ForecastHeader extends StatelessWidget {
  const ForecastHeader({
    super.key,
    required this.place,
    required this.status,
    required this.refreshable,
    required this.city,
    required this.onStatus,
    required this.more,
  });
  final String place, status;
  final bool refreshable;
  final VoidCallback city, onStatus, more;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Tap(
                onTap: city,
                label: 'Change location, $place',
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        place,
                        style: display.copyWith(
                          fontSize: 34,
                          letterSpacing: -.8,
                          height: 1.18,
                          shadows: shadow,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Icon(
                      CupertinoIcons.chevron_down,
                      size: 16,
                      color: paper,
                    ),
                  ],
                ),
              ),
            ),
            Tap(
              label: 'More',
              onTap: more,
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0x50121c36),
                  border: Border.all(color: const Color(0x66ffffff)),
                ),
                child: const Icon(
                  CupertinoIcons.ellipsis,
                  size: 23,
                  color: paper,
                ),
              ),
            ),
          ],
        ),
        Tap(
          onTap: onStatus,
          label: refreshable
              ? '$status. Refresh'
              : '$status. About this forecast',
          child: Row(
            children: [
              const Icon(CupertinoIcons.clock, size: 15, color: aqua),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  status,
                  style: const TextStyle(
                    color: white,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    shadows: shadow,
                  ),
                ),
              ),
              if (refreshable) ...[
                const SizedBox(width: 6),
                const Icon(CupertinoIcons.refresh, size: 14, color: paper),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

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
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          const SizedBox(width: 44),
          Expanded(
            child: Tap(
              onTap: city,
              label: 'Change location, $place',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        place,
                        style: display.copyWith(
                          fontSize: 33,
                          letterSpacing: -.8,
                          height: 1.12,
                          shadows: shadow,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    CupertinoIcons.chevron_down,
                    size: 15,
                    color: paper,
                  ),
                ],
              ),
            ),
          ),
          Tap(
            label: 'More',
            onTap: more,
            child: const Icon(
              CupertinoIcons.ellipsis_circle,
              size: 25,
              color: paper,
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
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                status,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  letterSpacing: .2,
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
  );
}

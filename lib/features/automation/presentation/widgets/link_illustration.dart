part of '../connection_art.dart';

class _LinkIllustration extends StatelessWidget {
  const _LinkIllustration({required this.running, required this.client});
  final DesktopClient client;
  final bool running;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        width: 244,
        height: 178,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _Cable(colors.mint, running)),
            ),
            Positioned(
              left: 0,
              top: 8,
              child: Transform.rotate(
                angle: -.10,
                child: _ConnectionTile(
                  glow: colors.primary,
                  child: const BrandLogo(size: 54, showName: false),
                ),
              ),
            ),
            Positioned(
              right: 0,
              bottom: 8,
              child: Transform.rotate(
                angle: .10,
                child: _ConnectionTile(
                  glow: client.tint,
                  child: Container(
                    width: 48,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          client.tint,
                          Color.lerp(client.tint, Colors.black, .4)!,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(client.icon, color: Colors.white, size: 29),
                  ),
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.panel,
                border: Border.all(color: colors.mint.withValues(alpha: .45)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(9),
                child: Icon(
                  running ? Icons.link_rounded : Icons.link_off_rounded,
                  size: 21,
                  color: colors.mint,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConnectionTile extends StatelessWidget {
  const _ConnectionTile({required this.glow, required this.child});
  final Color glow;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      height: 74,
      width: 74,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.panel,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.onSurface.withValues(alpha: .18)),
        boxShadow: [
          BoxShadow(
            color: glow.withValues(alpha: .18),
            blurRadius: 34,
            spreadRadius: 3,
          ),
        ],
      ),
      child: child,
    );
  }
}

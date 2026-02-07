import 'dart:ui';
import 'package:flutter/material.dart';

import 'crew_sign_in_out_models.dart';
import 'crew_sign_in_out_repo.dart';

import '../visitors/visitors_repo.dart';
import '../visitors/screens/visitors_kiosk_board_screen.dart';

import 'onboarding/crew_signinout_onboarding_screen.dart';

const Color kioskGreen = Color(0xFF1E8E3E);
const Color kioskRed = Color(0xFFC5221F);

class CrewSignInOutKioskScreen extends StatefulWidget {
  const CrewSignInOutKioskScreen({super.key});

  @override
  State<CrewSignInOutKioskScreen> createState() =>
      _CrewSignInOutKioskScreenState();
}

class _CrewSignInOutKioskScreenState extends State<CrewSignInOutKioskScreen> {
  bool _loaded = false;

  @override
  void initState() {
    super.initState();

    // Load kiosk crew once after first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await CrewSignInOutRepo.instance.ensureKioskLoaded();
      if (!mounted) return;
      setState(() => _loaded = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        CrewSignInOutRepo.instance,
        VisitorsRepo.instance,
      ]),
      builder: (_, __) {
        final crew = CrewSignInOutRepo.instance.eligibleCrew();

        final visitors = VisitorsRepo.instance.eligibleForKiosk();
        final visitorsSignedIn = visitors
            .where((v) => CrewSignInOutRepo.instance.isSignedIn(v.id))
            .length;

        final totalCrew = CrewSignInOutRepo.instance.totalKioskCrewCount();

        return Stack(
          children: [
            _kioskBackground(),
            Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                centerTitle: true,
                title: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset(
                          'assets/logos/in_out_logo.png',
                          height: 30,
                          filterQuality: FilterQuality.high,
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          "Sign In / Out",
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),

                    // ✅ SECRET SETUP BUTTON (tap strip under title)
                    // PIN REMOVED: opens setup directly.
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () async {
                        if (!mounted) return;
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                const CrewSigninOutOnboardingScreen(),
                          ),
                        );
                      },
                      child: const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: SizedBox(
                          height: 18,
                          width: 240,
                          child: Center(
                            child: Text(" ", style: TextStyle(fontSize: 10)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              body: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                      child: _glassPanel(
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _loaded
                                    ? "Crew: $totalCrew   •   Eligible: ${crew.length}"
                                    : "Loading crew…",
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.white70,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (visitorsSignedIn > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.10),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: Colors.white24),
                                ),
                                child: Text(
                                  "Visitors IN: $visitorsSignedIn",
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                    Expanded(
                      child: crew.isEmpty
                          ? const Center(
                              child: Text(
                                "No crew on this kiosk.\nOpen Setup to add crew.",
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.white70),
                              ),
                            )
                          : GridView.builder(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: _gridColumns(context),
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                    childAspectRatio: _tileAspectRatio(context),
                                  ),
                              itemCount: crew.length,
                              itemBuilder: (context, i) {
                                final c = crew[i];
                                final signedIn = CrewSignInOutRepo.instance
                                    .statusFor(c.id)
                                    .isSignedIn;

                                return _crewTile(
                                  name: c.fullName,
                                  position: c.position,
                                  signedIn: signedIn,
                                  onTap: () {
                                    CrewSignInOutRepo.instance.setSigned(
                                      crewId: c.id,
                                      signedIn: !signedIn,
                                      method: SignEventMethod.kiosk,
                                      performedByDisplayName: "Kiosk",
                                    );
                                  },
                                );
                              },
                            ),
                    ),

                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(
                              color: Colors.white.withOpacity(0.25),
                            ),
                            backgroundColor: Colors.white.withOpacity(0.06),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    const VisitorsKioskBoardScreen(),
                              ),
                            );
                          },
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.badge),
                              const SizedBox(width: 10),
                              const Text(
                                "Visitors",
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(width: 10),
                              if (visitorsSignedIn > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.14),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: Colors.white24),
                                  ),
                                  child: Text(
                                    "$visitorsSignedIn",
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  int _gridColumns(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final shortest = size.shortestSide;
    final isLandscape = size.width > size.height;

    if (shortest >= 600) return isLandscape ? 4 : 3;
    return isLandscape ? 3 : 2;
  }

  double _tileAspectRatio(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final shortest = size.shortestSide;
    final isLandscape = size.width > size.height;

    if (shortest >= 600) return isLandscape ? 3.2 : 2.6;
    return isLandscape ? 3.0 : 2.55;
  }

  Widget _kioskBackground() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A2A44), Color(0xFF223A5A), Color(0xFF14243A)],
        ),
      ),
    );
  }

  Widget _glassPanel({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.12)),
          ),
          padding: const EdgeInsets.all(12),
          child: child,
        ),
      ),
    );
  }

  Widget _crewTile({
    required String name,
    required String position,
    required bool signedIn,
    required VoidCallback onTap,
  }) {
    final Color base = signedIn ? kioskGreen : kioskRed;
    final r = BorderRadius.circular(18);

    return _Pressable3D(
      onTap: onTap,
      borderRadius: r,
      builder: (pressed) {
        final faceDarken = pressed ? 0.10 : 0.0;

        final outerShadowOpacity = pressed ? 0.14 : 0.40;
        final outerShadowBlur = pressed ? 7.0 : 18.0;
        final outerShadowOffset = pressed
            ? const Offset(0, 3)
            : const Offset(0, 12);

        final glowOpacity = pressed ? 0.08 : 0.22;
        final glowBlur = pressed ? 10.0 : 20.0;
        final glowOffset = pressed ? const Offset(0, 3) : const Offset(0, 10);

        final topHighlight = pressed
            ? Colors.white.withOpacity(0.10)
            : Colors.white.withOpacity(0.20);

        return Material(
          color: Colors.transparent,
          child: ClipRRect(
            borderRadius: r,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: r,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(base, Colors.white, 0.20)!,
                    Color.lerp(base, Colors.black, faceDarken)!,
                    Color.lerp(base, Colors.black, 0.22)!,
                  ],
                  stops: const [0.0, 0.55, 1.0],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(outerShadowOpacity),
                    blurRadius: outerShadowBlur,
                    offset: outerShadowOffset,
                  ),
                  BoxShadow(
                    color: base.withOpacity(glowOpacity),
                    blurRadius: glowBlur,
                    offset: glowOffset,
                  ),
                ],
                border: Border.all(color: Colors.white.withOpacity(0.14)),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.center,
                          colors: [topHighlight, Colors.transparent],
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(1.2),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: r.subtract(
                            const BorderRadius.all(Radius.circular(1.2)),
                          ),
                          border: Border.all(
                            color: Colors.black.withOpacity(
                              pressed ? 0.18 : 0.12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                  height: 1.1,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                position,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        _chip(signedIn),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _chip(bool signedIn) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.25),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white30),
      ),
      child: Text(
        signedIn ? "IN" : "OUT",
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _Pressable3D extends StatefulWidget {
  final VoidCallback onTap;
  final BorderRadius borderRadius;
  final Widget Function(bool pressed) builder;

  const _Pressable3D({
    required this.onTap,
    required this.borderRadius,
    required this.builder,
  });

  @override
  State<_Pressable3D> createState() => _Pressable3DState();
}

class _Pressable3DState extends State<_Pressable3D> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (_pressed == v) return;
    setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final scale = _pressed ? 0.97 : 1.0;
    final y = _pressed ? 6.0 : 0.0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        transform: Matrix4.identity()
          ..translate(0.0, y)
          ..scale(scale, scale),
        child: widget.builder(_pressed),
      ),
    );
  }
}

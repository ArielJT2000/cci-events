import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../domain/cci_event.dart';
import 'cci_nav.dart';
import 'create_event_page.dart';
import 'event_detail_page.dart';
import 'import_page.dart';
import 'scope.dart';
import 'settings_page.dart';
import 'widgets.dart';

/// Home al estilo CCI SPS (`pantallas/inicio.dart`): marca + hero + Explorar.
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.onOpenPeople,
    required this.onOpenScan,
  });

  final VoidCallback onOpenPeople;
  final VoidCallback onOpenScan;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  static const double _kInicioLogoScale = 0.7;
  var _eventsMenuOpen = false;

  late final AnimationController _heroAnimationController;
  late final AnimationController _textAnimationController;
  late final AnimationController _headerLogoController;
  late final Animation<double> _textOpacityAnimation;
  late final Animation<Offset> _cciEnterSlide;
  late final Animation<Offset> _logoEnterSlide;
  late final Animation<double> _logoEnterFade;
  late final Animation<double> _logoEnterScale;
  var _headerLogoRevealStarted = false;

  void _onTextProgressForLogo() {
    if (_headerLogoRevealStarted || !mounted) return;
    if (_textAnimationController.value >= 0.5) {
      _headerLogoRevealStarted = true;
      _headerLogoController.forward();
    }
  }

  @override
  void initState() {
    super.initState();
    _heroAnimationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _textAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _textOpacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _textAnimationController, curve: Curves.easeOut),
    );
    _cciEnterSlide =
        Tween<Offset>(begin: const Offset(0, -0.06), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _textAnimationController,
            curve: Curves.easeOutCubic,
          ),
        );
    _headerLogoController = AnimationController(
      duration: const Duration(milliseconds: 720),
      vsync: this,
    );
    _logoEnterSlide =
        Tween<Offset>(begin: const Offset(0.0, 0.14), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _headerLogoController,
            curve: const Interval(0.0, 1.0, curve: Curves.easeOutCubic),
          ),
        );
    _logoEnterFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _headerLogoController,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
      ),
    );
    _logoEnterScale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _headerLogoController,
        curve: const Interval(0.0, 1.0, curve: Curves.easeOutCubic),
      ),
    );
    _textAnimationController.addListener(_onTextProgressForLogo);

    Future<void>.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _heroAnimationController.forward();
      Future<void>.delayed(const Duration(milliseconds: 100), () {
        if (!mounted) return;
        _textAnimationController.forward();
      });
    });
  }

  @override
  void dispose() {
    _textAnimationController.removeListener(_onTextProgressForLogo);
    _heroAnimationController.dispose();
    _textAnimationController.dispose();
    _headerLogoController.dispose();
    super.dispose();
  }

  Future<void> _createEvent() async {
    await cciPush<void>(context, const CreateEventPage());
  }

  Future<void> _pickAndOpenEvent({required String sheetTitle}) async {
    final store = AttendeesScope.of(context);
    if (store.events.isEmpty) {
      showCciMessage(context, 'Todavía no hay eventos. Crea uno primero.');
      await _createEvent();
      return;
    }
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: CciColors.card,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(
                  sheetTitle,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              for (final event in store.events)
                ListTile(
                  leading: Icon(
                    Icons.event,
                    color: event.id == store.selectedEventId
                        ? CciColors.orange
                        : CciColors.muted,
                  ),
                  title: Text(event.name),
                  subtitle: Text(_eventSubtitle(event)),
                  selected: event.id == store.selectedEventId,
                  selectedColor: CciColors.orange,
                  onTap: () => Navigator.pop(context, event.id),
                ),
            ],
          ),
        );
      },
    );
    if (!mounted || selected == null) return;
    await store.selectEvent(selected);
    if (!mounted) return;
    await cciPush<void>(
      context,
      EventDetailPage(
        eventId: selected,
        onOpenPeople: widget.onOpenPeople,
        onOpenScan: widget.onOpenScan,
      ),
    );
  }

  Future<void> _enterEvent() async {
    await _pickAndOpenEvent(sheetTitle: 'Entrar a un evento');
  }

  Future<void> _deleteEvent() async {
    final store = AttendeesScope.of(context);
    if (store.events.isEmpty) {
      showCciMessage(context, 'No hay eventos para eliminar.');
      return;
    }
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: CciColors.card,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(
                  'Eliminar evento',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  'Se borran el evento y todas sus personas. No se puede deshacer.',
                  style: TextStyle(color: CciColors.muted, height: 1.35),
                ),
              ),
              for (final event in store.events)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline,
                    color: CciColors.bad,
                  ),
                  title: Text(event.name),
                  subtitle: Text(_eventSubtitle(event)),
                  onTap: () => Navigator.pop(context, event.id),
                ),
            ],
          ),
        );
      },
    );
    if (!mounted || selected == null) return;
    CciEvent? event;
    for (final item in store.events) {
      if (item.id == selected) {
        event = item;
        break;
      }
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: CciColors.card,
        title: const Text('¿Eliminar evento?'),
        content: Text(
          event == null
              ? 'Se borrará el evento y sus registros.'
              : 'Se borrará “${event.name}” y todas sus personas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Eliminar',
              style: TextStyle(color: CciColors.bad),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final error = await store.deleteEvent(selected);
    if (!mounted) return;
    showCciMessage(context, error ?? 'Evento eliminado.');
  }

  Future<void> _requireEvent(VoidCallback action) async {
    final store = AttendeesScope.of(context);
    if (store.selectedEvent != null) {
      action();
      return;
    }
    showCciMessage(context, 'Crea o selecciona un evento primero.');
    await _createEvent();
  }

  String _eventSubtitle(CciEvent event) {
    final days = event.days == 1 ? '1 día' : '${event.days} días';
    if (event.startsAt == null) return days;
    return '$days · ${event.startsAt!.day}/${event.startsAt!.month}/${event.startsAt!.year}';
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = cciIsWideLayout(size.width);
    final contentWidth = wide
        ? (size.width > kCciDesktopMaxWidth ? kCciDesktopMaxWidth : size.width)
        : size.width;
    final pad = cciHorizontalPadding(contentWidth);
    final logoL = wide
        ? 96.0 * _kInicioLogoScale
        : contentWidth * 0.20 * _kInicioLogoScale;

    return LayoutBuilder(
      builder: (context, constraints) {
        final panelWidth = constraints.maxWidth;
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: pad).copyWith(
              top: wide ? 20 : 8,
              bottom: MediaQuery.paddingOf(context).bottom + 24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(contentWidth: panelWidth, logoL: logoL),
                SizedBox(height: wide ? 28 : size.height * 0.018),
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: _buildHero(
                          contentWidth: panelWidth * 0.52,
                          screenHeight: size.height,
                          pad: pad,
                          compact: true,
                        ),
                      ),
                      const SizedBox(width: 36),
                      Expanded(
                        flex: 4,
                        child: _buildExplore(contentWidth: panelWidth * 0.42),
                      ),
                    ],
                  )
                else ...[
                  _buildHero(
                    contentWidth: panelWidth,
                    screenHeight: size.height,
                    pad: pad,
                    compact: false,
                  ),
                  SizedBox(height: size.height * 0.03),
                  _buildExplore(contentWidth: panelWidth),
                ],
                SizedBox(height: wide ? 24 : size.height * 0.04),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader({required double contentWidth, required double logoL}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: SlideTransition(
              position: _cciEnterSlide,
              child: AnimatedBuilder(
                animation: _textOpacityAnimation,
                builder: (context, child) {
                  return ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: _textOpacityAnimation.value,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'CENTRO CRISTIANO',
                            style: TextStyle(
                              fontFamily: kFontFamily,
                              color: CciColors.muted,
                              fontSize: contentWidth < 360 ? 12 : 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              height: 1.2,
                            ),
                          ),
                          Text(
                            'INTERNACIONAL',
                            style: TextStyle(
                              fontFamily: kFontFamily,
                              color: CciColors.muted,
                              fontSize: contentWidth < 360 ? 12 : 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Ajustes',
          onPressed: () => cciPush<void>(context, const SettingsPage()),
          icon: const Icon(Icons.settings_outlined, color: CciColors.muted),
        ),
        const SizedBox(width: 4),
        FadeTransition(
          opacity: _logoEnterFade,
          child: SlideTransition(
            position: _logoEnterSlide,
            child: ScaleTransition(
              scale: _logoEnterScale,
              alignment: Alignment.center,
              child: Image.asset(
                CciAssets.logoGloboGris,
                width: logoL,
                height: logoL,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return Image.asset(
                    CciAssets.logo,
                    width: logoL,
                    height: logoL,
                    fit: BoxFit.contain,
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHero({
    required double contentWidth,
    required double screenHeight,
    required double pad,
    required bool compact,
  }) {
    final mapWidth = compact
        ? contentWidth.clamp(0.0, 440.0)
        : (contentWidth - (pad * 0.15)).clamp(0.0, contentWidth);
    return FadeTransition(
      opacity: _heroAnimationController,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('MOSTREMOS', style: cciHeroSmall(contentWidth)),
          SizedBox(height: compact ? 10 : screenHeight * 0.015),
          Text('EL AMOR', style: cciHero(contentWidth)),
          SizedBox(height: compact ? 4 : screenHeight * 0.008),
          Text('DE DIOS', style: cciHero(contentWidth)),
          SizedBox(height: compact ? 10 : screenHeight * 0.015),
          Text('PARA QUE EL MUNDO CREA', style: cciHeroSmall(contentWidth)),
          SizedBox(height: compact ? 20 : screenHeight * 0.03),
          Align(
            alignment: compact ? Alignment.centerLeft : Alignment.center,
            child: Image.asset(
              CciAssets.mundo,
              width: mapWidth,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return Icon(
                  Icons.public,
                  size: contentWidth * 0.3,
                  color: CciColors.white,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExplore({required double contentWidth}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Explorar', style: cciSectionTitle(contentWidth)),
        const SizedBox(height: 16),
        _EventsExpandableMenu(
          expanded: _eventsMenuOpen,
          selectedEventName: AttendeesScope.of(context).selectedEvent?.name,
          onToggle: () => setState(() => _eventsMenuOpen = !_eventsMenuOpen),
          onEnterEvent: _enterEvent,
          onCreateEvent: _createEvent,
          onDeleteEvent: _deleteEvent,
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 1,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          childAspectRatio: contentWidth > 420 ? 4.2 : 3.4,
          children: [
            _ExploreTile(
              icon: Icons.upload_file_outlined,
              title: 'Importar',
              subtitle: 'CSV o Excel · actualiza Personas',
              onTap: () => _requireEvent(() {
                cciPush<void>(context, const ImportPage());
              }),
            ),
            _ExploreTile(
              icon: Icons.people_outline,
              title: 'Personas',
              subtitle: 'Ingreso y pases por enviar / enviados',
              onTap: () => _requireEvent(widget.onOpenPeople),
            ),
            _ExploreTile(
              icon: Icons.qr_code_scanner,
              title: 'Escanear',
              subtitle: () {
                final selected = AttendeesScope.of(context).selectedEvent;
                if (selected != null && selected.isMultiDay) {
                  return selected.isCheckInOpen()
                      ? 'Ingreso abierto desde 6:00 a.m.'
                      : 'Ingreso abre a las 6:00 a.m.';
                }
                return 'Check-in en la entrada';
              }(),
              onTap: () => _requireEvent(widget.onOpenScan),
            ),
          ],
        ),
      ],
    );
  }
}

class _EventsExpandableMenu extends StatelessWidget {
  const _EventsExpandableMenu({
    required this.expanded,
    required this.selectedEventName,
    required this.onToggle,
    required this.onEnterEvent,
    required this.onCreateEvent,
    required this.onDeleteEvent,
  });

  final bool expanded;
  final String? selectedEventName;
  final VoidCallback onToggle;
  final VoidCallback onEnterEvent;
  final VoidCallback onCreateEvent;
  final VoidCallback onDeleteEvent;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: CciColors.card.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: CciColors.line.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 12, 18),
                child: Row(
                  children: [
                    const Icon(
                      Icons.event_outlined,
                      color: CciColors.white,
                      size: 28,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Eventos',
                            style: TextStyle(
                              fontFamily: kFontFamily,
                              color: CciColors.white,
                              fontSize: screenWidth < 360 ? 17 : 19,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            selectedEventName == null
                                ? 'Entrar, crear o eliminar'
                                : 'Activo: $selectedEventName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: kFontFamily,
                              color: CciColors.muted,
                              fontSize: screenWidth < 360 ? 12 : 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: expanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 280),
                      child: const Icon(
                        Icons.expand_more,
                        color: CciColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Column(
              children: [
                const Divider(height: 1, color: CciColors.line),
                _EventsMenuItem(
                  icon: Icons.login_outlined,
                  title: 'Entrar a un evento',
                  subtitle: 'Ingreso, pases y acciones del evento',
                  onTap: onEnterEvent,
                ),
                _EventsMenuItem(
                  icon: Icons.add_circle_outline,
                  title: 'Crear evento',
                  subtitle: 'Nombre, fecha y duración en días',
                  onTap: onCreateEvent,
                ),
                _EventsMenuItem(
                  icon: Icons.delete_outline,
                  title: 'Eliminar evento',
                  subtitle: 'Borra el evento y todas sus personas',
                  onTap: onDeleteEvent,
                  danger: true,
                  isLast: true,
                ),
              ],
            ),
            crossFadeState: expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 280),
            sizeCurve: Curves.easeOutCubic,
          ),
        ],
      ),
    );
  }
}

class _EventsMenuItem extends StatelessWidget {
  const _EventsMenuItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isLast = false,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isLast;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final accent = danger ? CciColors.bad : CciColors.orange;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: isLast
            ? const BorderRadius.vertical(bottom: Radius.circular(24))
            : BorderRadius.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            children: [
              Icon(icon, color: accent, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: kFontFamily,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                        color: danger ? CciColors.bad : CciColors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontFamily: kFontFamily,
                        color: CciColors.muted,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: danger ? CciColors.bad : CciColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExploreTile extends StatelessWidget {
  const _ExploreTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    return Material(
      color: CciColors.card.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: CciColors.line.withValues(alpha: 0.7)),
          ),
          child: Row(
            children: [
              Icon(icon, color: CciColors.orange, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: kFontFamily,
                        color: CciColors.white,
                        fontSize: screenWidth < 360 ? 17 : 19,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.4,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: kFontFamily,
                        color: CciColors.muted,
                        fontSize: screenWidth < 360 ? 12 : 13,
                        fontWeight: FontWeight.w400,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: CciColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

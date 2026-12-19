import 'dart:async';

import 'package:flutter/material.dart';

import '../core/services/api_application_service.dart';
import '../core/services/api_category_service.dart';
import '../core/services/application_service.dart';
import '../core/services/category_service.dart';
import '../core/services/music_service.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/category_icon_helper.dart';
import '../models/application_model.dart';
import '../models/category_model.dart';
import '../models/display_mode.dart';
import '../services/ad_manager.dart';
import '../widgets/ad_popup.dart';
import '../widgets/ad_slot_view.dart';
import 'user/user_main_layout.dart';

class LoginScreen extends StatefulWidget {
  /// Parameter authService dipertahankan untuk kompatibilitas dengan caller lama
  final dynamic authService;
  final CategoryService? categoryService;
  final ApplicationService? applicationService;
  final MusicService? musicService;

  const LoginScreen({
    super.key,
    this.authService,
    this.categoryService,
    this.applicationService,
    this.musicService,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with WidgetsBindingObserver {
  late final CategoryService _categoryService;
  late final ApplicationService _applicationService;
  List<CategoryModel> _categories = [];
  bool _isLoadingCategories = true;
  bool _categoryLoadFailed = false;
  bool _homeAdShown = false;
  ApplicationModel? _appConfig;
  Timer? _categoryRefreshTimer;
  bool _appIsResumed = true;
  bool _isRefreshingCategories = false;

  // Slot banner halaman utama yang sudah ditutup pengguna pada sesi ini.
  bool _homeTopAdClosed = false;
  bool _homeBottomAdClosed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _categoryService = widget.categoryService ?? ApiCategoryService();
    _applicationService = widget.applicationService ?? ApiApplicationService();
    _loadCategories();
    _loadAppConfig();
    _startCategoryRefreshTimer();
  }

  void _startCategoryRefreshTimer() {
    _categoryRefreshTimer?.cancel();
    _categoryRefreshTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_appIsResumed && mounted) {
        _loadCategories(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _categoryRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appIsResumed = state == AppLifecycleState.resumed;
    if (_appIsResumed) {
      // Ambil ulang urutan & visibilitas kategori terbaru dari admin web.
      _loadCategories(silent: true);
    }
  }

  Future<void> _loadAppConfig() async {
    try {
      final config = await _applicationService.getApplicationConfig();
      if (!mounted) return;
      setState(() => _appConfig = config);
      AdManager.instance.configure(config);

      if (!config.isAdsHomeActive) return;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _homeAdShown) return;
        if (!hasAdPopupContent(config.adsHomeConfig)) return;
        _homeAdShown = true;
        showAdPopup(context, config.adsHomeConfig);
      });
    } catch (e) {
      debugPrint('Login screen app config load error: $e');
    }
  }

  Future<void> _loadCategories({bool silent = false}) async {
    if (silent && _isRefreshingCategories) return;
    if (!silent) {
      setState(() {
        _isLoadingCategories = true;
        _categoryLoadFailed = false;
      });
    }

    _isRefreshingCategories = silent;
    try {
      final categories = await _categoryService.getCategories();
      if (!mounted) return;
      final activeCategories = categories
          .where((category) => category.isActive)
          .toList();
      final unchanged = silent && _sameCategoryOrder(activeCategories);
      if (unchanged && !_isLoadingCategories && !_categoryLoadFailed) {
        return;
      }
      setState(() {
        // Kategori yang dinonaktifkan lewat admin tidak boleh tampil ke user.
        if (!unchanged) _categories = activeCategories;
        _isLoadingCategories = false;
        _categoryLoadFailed = false;
      });
    } catch (e) {
      debugPrint('Gagal memuat kategori di halaman landing: $e');
      if (!mounted) return;
      if (!silent) {
        setState(() {
          _isLoadingCategories = false;
          _categoryLoadFailed = true;
        });
      }
    } finally {
      _isRefreshingCategories = false;
    }
  }

  bool _sameCategoryOrder(List<CategoryModel> next) {
    if (next.length != _categories.length) return false;
    for (var i = 0; i < next.length; i++) {
      final a = next[i];
      final b = _categories[i];
      if (a.songcategoryid != b.songcategoryid ||
          a.songcategoryname != b.songcategoryname ||
          a.menuLayout != b.menuLayout ||
          a.icon != b.icon ||
          a.iconImage != b.iconImage ||
          a.iconUrl != b.iconUrl ||
          a.isActive != b.isActive) {
        return false;
      }
    }
    return true;
  }

  void _navigateToMain(
    BuildContext context, {
    int? categoryId,
    DisplayMode displayMode = DisplayMode.normal,
  }) {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => UserMainLayout(
          initialCategoryFilter: categoryId,
          initialDisplayMode: displayMode,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isCompactHeight = constraints.maxHeight < 760;
              final logoHeight = isCompactHeight ? 126.0 : 186.0;

              // Batas tinggi slot iklan halaman utama. Kedua slot berada di
              // luar area scroll agar tidak pernah menimpa konten satu sama
              // lain (platform view AdMob tidak selalu ter-clip oleh scroll).
              final double homeAdMaxHeight = (constraints.maxHeight * 0.33)
                  .clamp(160.0, 320.0)
                  .toDouble();

              // Slot iklan bawah hanya dirender bila aktif dan belum ditutup.
              final bool homeBottomAdVisible =
                  _appConfig != null &&
                  _appConfig!.isAdsHomeBottomActive &&
                  !_homeBottomAdClosed;

              return Column(
                children: [
                  // Banner iklan atas halaman utama (layar landing).
                  if (_appConfig != null && !_homeTopAdClosed)
                    AdSlotView(
                      key: const ValueKey('ad_slot_home_top'),
                      ad: _appConfig!.adsHomeTopConfig,
                      active: _appConfig!.isAdsHomeTopActive,
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
                      maxHeight: homeAdMaxHeight,
                      onClose: () => setState(() => _homeTopAdClosed = true),
                    ),

                  Expanded(
                    key: const ValueKey('landing_main_scroll'),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SizedBox(height: isCompactHeight ? 8 : 14),

                          // Methodist Cross & Flame Logo (Transparent PNG)
                          SizedBox(
                            height: logoHeight,
                            child: Image.asset(
                              'asset/image/logo_nrm_transparent.png',
                              fit: BoxFit.contain,
                            ),
                          ),

                          SizedBox(height: isCompactHeight ? 10 : 16),

                          // App Title: NRM (Merah Tebal)
                          Text(
                            'NRM',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: isCompactHeight ? 46 : 58,
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFFE52020),
                              letterSpacing: 2.0,
                            ),
                          ),

                          SizedBox(height: isCompactHeight ? 4 : 8),

                          // Subtitle: (Nyanyian Rohani Methodist)
                          Text(
                            '(Nyanyian Rohani Methodist)',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: isCompactHeight ? 15 : 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.accentSky,
                              letterSpacing: 0.2,
                            ),
                          ),

                          SizedBox(height: isCompactHeight ? 18 : 24),

                          // Pilihan kategori & mode tampilan dalam satu baris ikon.
                          // Ketuk salah satu untuk langsung masuk.
                          SizedBox(
                            key: const ValueKey('landing_category_selector'),
                            width: double.infinity,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SizedBox(height: isCompactHeight ? 8 : 10),
                                _buildSelectionRow(
                                  context,
                                  availableWidth: constraints.maxWidth - 48,
                                ),
                                if (_categoryLoadFailed &&
                                    !_isLoadingCategories &&
                                    _categories.isEmpty)
                                  Align(
                                    alignment: Alignment.center,
                                    child: TextButton.icon(
                                      onPressed: _loadCategories,
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 6,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      icon: const Icon(
                                        Icons.refresh_rounded,
                                        size: 16,
                                        color: AppColors.accentSky,
                                      ),
                                      label: const Text(
                                        'Muat ulang kategori',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.accentSky,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),

                          SizedBox(height: isCompactHeight ? 8 : 14),
                        ],
                      ),
                    ),
                  ),

                  // Footer terpusat. Saat slot iklan bawah aktif, footer berada
                  // tepat di atas iklan dan iklan menempel di dasar layar.
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      4,
                      24,
                      homeBottomAdVisible
                          ? 8
                          : (constraints.maxHeight * 0.12).clamp(56.0, 150.0),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: const [
                        Text(
                          'by : Estomihi FP Simatupang',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            height: 1.35,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Jemaat GMI Jakarta Pusat',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Banner iklan bawah halaman utama (layar landing),
                  // ditempel paling bawah layar.
                  if (homeBottomAdVisible)
                    AdSlotView(
                      key: const ValueKey('ad_slot_home_bottom'),
                      ad: _appConfig!.adsHomeBottomConfig,
                      active: _appConfig!.isAdsHomeBottomActive,
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                      // Slot bawah berada di luar area scroll; beri ruang
                      // maksimum agar iklan utuh, dan bila tidak muat slot
                      // tidak ditampilkan (bukan dipotong).
                      maxHeight: homeAdMaxHeight,
                      onClose: () => setState(() => _homeBottomAdClosed = true),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionRow(
    BuildContext context, {
    required double availableWidth,
  }) {
    if (_isLoadingCategories) {
      return const SizedBox(
        height: 110,
        child: Center(
          child: SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.accentSky),
            ),
          ),
        ),
      );
    }

    // Semua kategori aktif dari API ditampilkan langsung; visibilitas sudah
    // diatur lewat status aktif kategori di admin web.
    final categoryTiles = <Widget>[
      for (var index = 0; index < _categories.length; index++)
        _buildCategoryTile(context, index),
    ];

    // Menu mengisi baris lebih dulu, lalu kategori melanjutkan di baris yang
    // sama bila masih ada slot kosong. Semuanya dalam satu grid 3 kolom.
    final allTiles = categoryTiles;

    if (allTiles.isEmpty) {
      return const SizedBox.shrink();
    }

    return _buildThreeColumnGrid(allTiles, availableWidth);
  }

  /// Grid 3 kolom tetap, rata kiri. Item yang tidak dirender tidak menggeser
  /// posisi kolom item lain.
  Widget _buildThreeColumnGrid(List<Widget> tiles, double availableWidth) {
    const spacing = 12.0;
    const columns = 3;
    final itemWidth = ((availableWidth - spacing * (columns - 1)) / columns)
        .floorToDouble();

    return Wrap(
      spacing: spacing,
      runSpacing: 14,
      children: [
        for (final tile in tiles)
          SizedBox(
            width: itemWidth,
            child: Center(child: tile),
          ),
      ],
    );
  }

  Widget _buildCategoryTile(BuildContext context, int index) {
    final category = _categories[index];
    final spec = categoryIconSpec(category, index);
    final label = category.name;

    return _IconOptionTile(
      key: ValueKey('landing_category_${category.songcategoryid}'),
      icon: spec.icon,
      color: spec.color,
      imageUrl: spec.imageUrl,
      label: label,
      selected: false,
      labelMaxLines: 4,
      onTap: () {
        _navigateToMain(
          context,
          categoryId: category.songcategoryid,
          displayMode: category.isLirikLayout
              ? DisplayMode.textOnly
              : DisplayMode.normal,
        );
      },
    );
  }
}

class _IconOptionTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String? imageUrl;
  final String label;
  final bool selected;
  final int labelMaxLines;
  final VoidCallback? onTap;

  const _IconOptionTile({
    super.key,
    required this.icon,
    required this.color,
    this.imageUrl,
    required this.label,
    required this.selected,
    this.labelMaxLines = 2,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.accentCyan.withValues(alpha: 0.10)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected
                    ? AppColors.accentCyan.withValues(alpha: 0.75)
                    : Colors.transparent,
                width: 1.4,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            color,
                            Color.lerp(color, Colors.black, 0.28)!,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.28),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(
                              alpha: selected ? 0.55 : 0.28,
                            ),
                            blurRadius: selected ? 14 : 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: imageUrl == null
                            ? Stack(
                                children: [
                                  // Kilau lembut agar ikon terasa seperti app icon.
                                  Positioned(
                                    top: 4,
                                    left: 6,
                                    right: 6,
                                    child: Container(
                                      height: 18,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.18,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                                  Center(
                                    child: Icon(
                                      icon,
                                      color: Colors.white,
                                      size: 32,
                                    ),
                                  ),
                                ],
                              )
                            // Ikon unggahan memenuhi kotak tanpa padding sama
                            // sekali; kelebihan gambar dipotong mengikuti sudut.
                            : Image.network(
                                imageUrl!,
                                width: 60,
                                height: 60,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Center(
                                  child: Icon(
                                    icon,
                                    color: Colors.white,
                                    size: 32,
                                  ),
                                ),
                              ),
                      ),
                    ),
                    if (selected)
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: Container(
                          width: 17,
                          height: 17,
                          decoration: BoxDecoration(
                            color: AppColors.accentCyan,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFF061121),
                              width: 1.6,
                            ),
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 11,
                            color: Color(0xFF061121),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: labelMaxLines,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.15,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    color: selected ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

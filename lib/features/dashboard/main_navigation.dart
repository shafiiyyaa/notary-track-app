import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../dashboard/view/dashboard_screen.dart';
import '../document/document_list/view/document_list_screen.dart';
import '../document/add_document/view/add_doc_screen.dart';
import '../profile/view/profile_screen.dart';
import '../pic/view/pic_client_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;
  bool _isReloading = false;

  final GlobalKey<HomeScreenState> _dashboardKey = GlobalKey<HomeScreenState>();
  final GlobalKey<DocumentListScreenState> _documentListKey =
      GlobalKey<DocumentListScreenState>();
  final GlobalKey<PicScreenState> _picScreenKey =
      GlobalKey<PicScreenState>();

  late final List<Widget> _screens = [
    HomeScreen(key: _dashboardKey),
    PicScreen(key: _picScreenKey),
    DocumentListScreen(key: _documentListKey),
    const ProfileScreen(),
  ];

  void _reloadAllPages() {
    _dashboardKey.currentState?.refreshData();
    _documentListKey.currentState?.refreshDocuments();
    _picScreenKey.currentState?.refreshDocuments();
  }

  Future<void> _handleGlobalRefresh() async {
    setState(() => _isReloading = true);
    _reloadAllPages();
    await Future.delayed(const Duration(milliseconds: 500));
    if (mounted) setState(() => _isReloading = false);
  }

  bool get _isOnPekerjaanTab => _selectedIndex == 2;

  Widget _buildPersistentHeader(BuildContext context) {
    final today = DateFormat('dd/MM/yyyy').format(DateTime.now());
    return Container(
      color: Theme.of(context).colorScheme.primary,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(
            children: [
              SizedBox(
                width: 42,
                height: 42,
                child: Image.asset(
                  "assets/images/logo notaris.png",
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "SAPTADI SETYA NUGRAHA, S.H., M.M., M.Kn.",
                      style: GoogleFonts.comfortaa(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      "Monitoring Pekerjaan Kantor Notaris/PPAT — $today",
                      style: const TextStyle(fontSize: 10, color: Colors.white70),
                    ),
                  ],
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  padding: EdgeInsets.zero,
                  onPressed: _isReloading ? null : _handleGlobalRefresh,
                  icon: _isReloading
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        )
                      : Icon(
                          Icons.refresh,
                          size: 18,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;

    return Scaffold(
      body: Column(
        children: [
          _buildPersistentHeader(context),
          Expanded(
            child: IndexedStack(index: _selectedIndex, children: _screens),
          ),
        ],
      ),
      floatingActionButton: _isOnPekerjaanTab
          ? FloatingActionButton(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AddDocumentScreen(),
                  ),
                );
                if (result == true) {
                  _documentListKey.currentState?.refreshDocuments();
                }
              },
              backgroundColor: primaryColor,
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: BottomAppBar(
        color: primaryColor,
        child: SizedBox(
          height: 64,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildNavItem(context, Icons.home, 'Home', 0),
              _buildNavItem(context, Icons.people_outline, 'PIC', 1),
              _buildNavItem(context, Icons.assignment, 'Pekerjaan', 2),
              _buildNavItem(context, Icons.person, 'Akun', 3),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context,
    IconData icon,
    String label,
    int index,
  ) {
    final isSelected = _selectedIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedIndex = index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: isSelected ? Colors.white : Colors.white70,
            size: 24,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.white70,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}
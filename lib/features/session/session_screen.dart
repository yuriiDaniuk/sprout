import 'package:provider/provider.dart';

import '../auth/state/auth_operation.dart';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/theme/sprout_theme.dart';
import '../../core/widgets/sprout_icon.dart';
import '../auth/auth_scope.dart';
import '../auth/data/auth_repository.dart';
import '../plants/state/plants_model.dart';
import '../auth/auth_action.dart';
import '../profile/edit_profile_screen.dart';
import '../home/home_screen.dart';
import '../profile/change_password_screen.dart';
import '../profile/profile_screen.dart';
import 'app_user.dart';

class SessionScreen extends StatefulWidget {
  const SessionScreen({super.key});

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen>
    with AuthAction<SessionScreen>, WidgetsBindingObserver {
  int _tab = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      if (mounted) context.read<PlantsModel>().load();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<PlantsModel>().refreshDay();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  String get analyticsScreen => _tab == 0 ? 'home' : 'profile';
  Future<void> _logout() async {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    final repository = AuthScope.of(context).repository;
    if (!await runAction(repository.signOut) &&
        mounted &&
        actionError != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(actionError!)));
    }
  }

  void _select(int tab) {
    if (_tab == tab) return;
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    setState(() => _tab = tab);
    AuthScope.of(context).analytics.screen(tab == 0 ? 'home' : 'profile');
  }

  @override
  Widget build(BuildContext context) =>
      ChangeNotifierProvider<AuthOperation>.value(
        value: operation,
        child: Consumer<AuthOperation>(
          builder: (context, _, _) => _content(context),
        ),
      );

  Widget _content(BuildContext context) {
    return Consumer<AuthRepository>(
      builder: (context, repository, _) {
        final user = repository.currentUser;
        if (user == null) return const SizedBox.shrink();
        return _buildSession(context, user);
      },
    );
  }

  Widget _buildSession(BuildContext context, AppUser user) => Scaffold(
    backgroundColor: _tab == 0 ? SproutColors.home : Colors.white,
    body: SafeArea(
      bottom: false,
      child: IndexedStack(
        index: _tab,
        children: [
          HomeScreen(user: user),
          ProfileScreen(
            user: user,
            onHome: () => _select(0),
            loggingOut: busy,
            onEditProfile: () => Navigator.of(context).push(
              CupertinoPageRoute<void>(
                builder: (_) => const EditProfileScreen(),
              ),
            ),
            onLogout: _logout,
            onChangePassword: () {
              Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) => const ChangePasswordScreen(),
                ),
              );
            },
          ),
        ],
      ),
    ),
    bottomNavigationBar: _SproutTabs(selected: _tab, onSelected: _select),
  );
}

class _SproutTabs extends StatelessWidget {
  const _SproutTabs({required this.selected, required this.onSelected});

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: SproutColors.border)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Row(
          children: [
            for (var tab = 0; tab < 2; tab++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: selected == tab,
                  child: InkWell(
                    key: ValueKey(tab == 0 ? 'tab-home' : 'tab-profile'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onSelected(tab),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SproutIcon(
                          '${tab == 0 ? 'home' : 'profile'}-'
                          '${selected == tab ? 'active' : 'inactive'}',
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tab == 0 ? 'Home' : 'Profile',
                          style: sproutText(
                            11,
                            weight: selected == tab
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: selected == tab
                                ? const Color(0xFF143326)
                                : SproutColors.green,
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
  );
}

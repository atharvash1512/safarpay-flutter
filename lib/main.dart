import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:myapp/activity.dart';
import 'package:myapp/addexpense.dart';
import 'package:myapp/creategrp.dart';
import 'package:myapp/first.dart';
import 'package:myapp/grpmodel.dart';
import 'package:myapp/joingrp.dart';
import 'package:myapp/login.dart';
import 'package:myapp/mainscreen.dart';
import 'package:myapp/profile.dart';
import 'package:myapp/services/auth_service.dart';
import 'package:myapp/signup.dart';
import 'package:myapp/viewgrp.dart';
import 'package:myapp/settlement.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const SafarPayApp());
}

class SafarPayApp extends StatelessWidget {
  const SafarPayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SAFAR Pay',
      theme: ThemeData(
        primarySwatch: Colors.green,
      ),
      home: const AuthGate(),
      routes: {
        '/': (context) => const AuthGate(),
        '/login': (context) => const LoginPage(),
        '/signup': (context) => const SignUpPage(),
        '/home': (context) => const MainScreen(),
        '/creategrp': (context) => const CreateGroupPage(),
        '/joingrp': (context) => const JoinGroupPage(),
        '/viewgrp': (context) => const ViewGroupsPage(),
        '/activity': (context) => const ActivityPage(),
        '/profile': (context) => const ProfilePage(),
      },
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case '/addexpense':
            GroupModel? group;
            ExpenseModel? expense;
            final args = settings.arguments;
            if (args is GroupModel) {
              group = args;
            } else if (args is Map<String, dynamic>) {
              group = args['group'] as GroupModel?;
              expense = args['expense'] as ExpenseModel?;
            }
            return MaterialPageRoute(
              builder: (_) => AddExpensePage(
                preselectedGroup: group,
                initialExpense: expense,
              ),
            );
          case '/settlement':
            final group = settings.arguments as GroupModel;
            return MaterialPageRoute(
              builder: (_) => SettlementPage(group: group),
            );
          default:
            return null;
        }
      },
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();

    return StreamBuilder<User?>(
      stream: authService.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.data != null) {
          return const MainScreen();
        }

        return const WelcomeScreen();
      },
    );
  }
}

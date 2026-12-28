import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app_state.dart';
import 'core/design_system/tokens.dart';
import 'core/env.dart';
import 'data/repositorio.dart';
import 'data/repositorio_firestore.dart';
import 'features/auth/data/auth_fake.dart';
import 'features/auth/data/auth_firebase.dart';
import 'features/auth/domain/auth_repository.dart';
import 'features/barbearias/presentation/barbearia_page.dart';
import 'features/barbearias/presentation/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Repositorio repo = RepositorioSeed();
  AuthRepository auth = AuthRepositoryFake();
  String? aviso;

  try {
    await Firebase.initializeApp(options: Env.firebaseOptions);
    auth = AuthRepositoryFirebase();
    try {
      final firestore = await RepositorioFirestore.carregar();
      repo = firestore;
    } catch (e) {
      // Firestore em modo produção nega tudo até publicar
      // firestore.rules: Auth continua real, dados caem para seed.
      aviso =
          'Firebase Auth conectado (${Env.label}), mas o Firestore '
          'ainda não liberou os dados — falta publicar as regras '
          '(firestore.rules). Mostrando dados de demonstração.';
    }
  } catch (e) {
    aviso =
        'Não consegui conectar no Firebase (${Env.label}). '
        'Rodando em modo demonstração local.';
  }

  runApp(NavalhaApp(repo: repo, auth: auth, aviso: aviso));
}

class NavalhaApp extends StatelessWidget {
  const NavalhaApp({super.key, this.repo, this.auth, this.aviso});

  final Repositorio? repo;
  final AuthRepository? auth;
  final String? aviso;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) {
        final cubit = AppCubit(
          repo ?? RepositorioSeed(),
          auth ?? AuthRepositoryFake(),
          aviso: aviso,
        );
        final r = cubit.repo;
        if (r is RepositorioFirestore) {
          r.aoMudar = cubit.recarregar;
        }
        return cubit;
      },
      child: MaterialApp(
        title: Env.isProd ? 'Navalha' : 'Navalha (${Env.label})',
        debugShowCheckedModeBanner: false,
        theme: navalhaTheme(),
        // Entrada pelo link da barbearia: /b/<slug>
        onGenerateRoute: (settings) {
          final nome = settings.name ?? '/';
          final partes = nome.split('/').where((p) => p.isNotEmpty).toList();
          if (partes.length == 2 && partes[0] == 'b') {
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => BarbeariaPage(slug: partes[1]),
            );
          }
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => const HomePage(),
          );
        },
      ),
    );
  }
}

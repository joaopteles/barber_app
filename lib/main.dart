import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app_state.dart';
import 'core/design_system/tokens.dart';
import 'core/env.dart';
import 'data/repositorio.dart';
import 'features/auth/data/auth_fake.dart';
import 'features/barbearias/presentation/barbearia_page.dart';
import 'features/barbearias/presentation/home_page.dart';

void main() {
  // PONTO DE TROCA DO FIREBASE: quando as configs dos projetos
  // navalha-qa/navalha-prod chegarem (Env.hasFirebaseConfig), aqui
  // entram AuthRepositoryFirebase e RepositorioFirestore no lugar
  // dos fakes. Nenhuma tela muda. Ver docs/ambientes.md.
  runApp(const NavalhaApp());
}

class NavalhaApp extends StatelessWidget {
  const NavalhaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AppCubit(RepositorioSeed(), AuthRepositoryFake()),
      child: MaterialApp(
        title: Env.isProd ? 'Navalha' : 'Navalha (${Env.label})',
        debugShowCheckedModeBanner: false,
        theme: navalhaTheme(),
        // Entrada pelo link da barbearia: /b/<slug>
        // (ex.: navalha.app/b/domcorte). Na web com hash, a URL fica
        // .../barber_app/#/b/domcorte e cai direto na página dela.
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

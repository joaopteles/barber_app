import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app_state.dart';
import 'core/design_system/tokens.dart';
import 'core/env.dart';
import 'data/repositorio.dart';
import 'features/barbearias/presentation/home_page.dart';

void main() {
  // Firebase entra aqui quando houver config via --dart-define
  // (Env.hasFirebaseConfig). Sem config, roda com seed em memória.
  runApp(const NavalhaApp());
}

class NavalhaApp extends StatelessWidget {
  const NavalhaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AppCubit(RepositorioSeed()),
      child: MaterialApp(
        title: Env.isProd ? 'Navalha' : 'Navalha (${Env.label})',
        debugShowCheckedModeBanner: false,
        theme: navalhaTheme(),
        home: const HomePage(),
      ),
    );
  }
}

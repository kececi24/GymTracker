import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'data/datasources/firebase_auth_data_source.dart';
import 'data/repositories/firebase_auth_repository.dart';
import 'domain/repositories/auth_repository.dart';

final firebaseAuthDataSourceProvider = Provider<AuthDataSource>(
  (ref) => FirebaseAuthDataSource(FirebaseAuth.instance, GoogleSignIn.instance),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => FirebaseAuthRepository(ref.watch(firebaseAuthDataSourceProvider)),
);

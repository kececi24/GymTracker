import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

Future<Options> progressAuthOptions({String? expectedUid}) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null || (expectedUid != null && user.uid != expectedUid)) {
    throw StateError('Sign in to view progress.');
  }
  final token = await user.getIdToken();
  if (token == null) throw StateError('Sign in to view progress.');
  return Options(headers: {'Authorization': 'Bearer $token'});
}

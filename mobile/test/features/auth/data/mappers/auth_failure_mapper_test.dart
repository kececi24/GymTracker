import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:gymtracker/features/auth/data/mappers/auth_failure_mapper.dart';
import 'package:gymtracker/features/auth/domain/failures/auth_failure.dart';

void main() {
  group('firebaseFailureTypeForCode', () {
    const cases = <String, AuthFailureType>{
      'invalid-email': AuthFailureType.invalidEmail,
      'user-disabled': AuthFailureType.userDisabled,
      'user-not-found': AuthFailureType.invalidCredentials,
      'wrong-password': AuthFailureType.invalidCredentials,
      'invalid-credential': AuthFailureType.invalidCredentials,
      'email-already-in-use': AuthFailureType.emailAlreadyInUse,
      'weak-password': AuthFailureType.weakPassword,
      'operation-not-allowed': AuthFailureType.operationNotAllowed,
      'network-request-failed': AuthFailureType.network,
      'too-many-requests': AuthFailureType.tooManyRequests,
      'unrecognized-code': AuthFailureType.signInFailed,
    };

    for (final entry in cases.entries) {
      test('${entry.key} maps to ${entry.value.name}', () {
        expect(firebaseFailureTypeForCode(entry.key), entry.value);
      });
    }
  });

  group('googleFailureTypeForCode', () {
    test('cancellation remains a non-error domain outcome', () {
      expect(
        googleFailureTypeForCode(GoogleSignInExceptionCode.canceled),
        AuthFailureType.cancelled,
      );
    });

    test('configuration failures are classified consistently', () {
      expect(
        googleFailureTypeForCode(
          GoogleSignInExceptionCode.clientConfigurationError,
        ),
        AuthFailureType.configuration,
      );
      expect(
        googleFailureTypeForCode(
          GoogleSignInExceptionCode.providerConfigurationError,
        ),
        AuthFailureType.configuration,
      );
    });

    test('other Google failures use the safe sign-in failure', () {
      expect(
        googleFailureTypeForCode(GoogleSignInExceptionCode.unknownError),
        AuthFailureType.googleSignInFailed,
      );
    });
  });
}

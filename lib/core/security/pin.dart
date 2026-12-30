import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Hashes/verifies the optional caregiver PIN.
///
/// The PIN protects *destructive configuration only* — never communication
/// (spec, FR-15, acceptance test 13). A per-install salt is not persisted
/// separately; instead a fixed application salt plus the PIN is hashed. This is
/// deliberately lightweight: the PIN guards accidental edits, it is not a
/// security boundary against a determined attacker with device access.
class CaregiverPin {
  CaregiverPin._();

  static const String _salt = 'speakeasy.caregiver.v1';

  static String hash(String pin) {
    final bytes = utf8.encode('$_salt:$pin');
    return sha256.convert(bytes).toString();
  }

  static bool verify(String pin, String? storedHash) {
    if (storedHash == null || storedHash.isEmpty) return true; // no PIN set
    return hash(pin) == storedHash;
  }

  static bool isValidFormat(String pin) =>
      pin.length >= 4 && pin.length <= 8 && int.tryParse(pin) != null;
}

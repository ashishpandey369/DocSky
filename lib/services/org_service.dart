import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/organisation.dart';
import 'drive_service.dart';

enum JoinStatus { approved, pending }

class JoinOrgResult {
  final JoinStatus status;
  final Organisation org;

  const JoinOrgResult({required this.status, required this.org});
}

// ─────────────────────────────────────────────
//  ORG SERVICE
//  All Firestore operations for organisations
// ─────────────────────────────────────────────
class OrgService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;
  static const _collection = 'organisations';

  static const _keyOrgId = 'org_id';
  static const _keyOrgName = 'org_name';
  static const _keyOrgType = 'org_type';
  static const _keyMemberEmail = 'org_member_email';
  static const _keyMemberName = 'org_member_name';
  static const _keyMemberRole = 'org_member_role';
  static const _keyDriveFolderId = 'org_drive_folder_id';

  // ── Salted SHA-256 password hashing (supports legacy unsalted hashes) ─────
  static String _hashPasswordSalted(String password) {
    final rng = Random.secure();
    final saltBytes = List<int>.generate(16, (_) => rng.nextInt(256));
    final salt = base64UrlEncode(saltBytes);
    final digest = sha256.convert(utf8.encode('$salt:$password')).toString();
    return '$salt:$digest';
  }

  static bool _verifyPassword(String password, String storedHash) {
    if (storedHash.contains(':')) {
      final parts = storedHash.split(':');
      if (parts.length == 2) {
        final salt = parts[0];
        final expected = parts[1];
        final actual = sha256.convert(utf8.encode('$salt:$password')).toString();
        return actual == expected;
      }
    }
    // Legacy unsalted SHA-256 fallback
    final legacy = sha256.convert(utf8.encode(password)).toString();
    return legacy == storedHash;
  }

  // ── Generate Org ID from name ──────────────────────────────────────────────
  static String generateOrgId(String orgName) {
    return orgName
        .trim()
        .replaceAll(RegExp(r'[^\w\s]'), '')
        .replaceAll(RegExp(r'\s+'), '_');
  }

  // ── Check if Org ID already exists ────────────────────────────────────────
  static Future<bool> orgIdExists(String orgId) async {
    final doc = await _db.collection(_collection).doc(orgId).get();
    return doc.exists;
  }

  // ── Create Organisation ────────────────────────────────────────────────────
  static Future<void> createOrganisation({
    required String orgName,
    required String orgType,
    required String password,
    required String adminEmail,
    required String adminName,
    required String driveFolderId,
  }) async {
    final orgId = generateOrgId(orgName);

    if (await orgIdExists(orgId)) {
      throw Exception('Organisation ID "$orgId" is already taken.');
    }

    final org = Organisation(
      orgId: orgId,
      orgName: orgName,
      orgType: orgType,
      passwordHash: _hashPasswordSalted(password),
      createdBy: adminEmail,
      createdAt: DateTime.now(),
      driveFolderId: driveFolderId,
      members: [
        OrgMember(
          name: adminName,
          email: adminEmail,
          role: 'admin',
          joinedAt: DateTime.now(),
        ),
      ],
      memberEmails: [adminEmail.toLowerCase()],
      pendingRequests: const [],
      pendingEmails: const [],
    );

    await _db.collection(_collection).doc(orgId).set(org.toMap());
  }

  // ── Request / Join Organisation with password ──────────────────────────────
  // Approved members enter immediately; new users push an approval request
  // to the org admin in Firestore and must wait until approved.
  static Future<JoinOrgResult> joinOrganisation({
    required String orgId,
    required String password,
    required String memberEmail,
    required String memberName,
  }) async {
    final docRef = _db.collection(_collection).doc(orgId);
    final doc = await docRef.get();

    if (!doc.exists) {
      throw Exception('Organisation "$orgId" does not exist.');
    }

    final data = Map<String, dynamic>.from(doc.data()!);
    final org = Organisation.fromMap(data);

    if (!_verifyPassword(password, org.passwordHash)) {
      throw Exception('Incorrect password. Please try again.');
    }

    final lowerEmail = memberEmail.toLowerCase();

    // Already an approved member -> allow entry & backfill memberEmails if needed
    final existingMember = org.memberByEmail(memberEmail);
    if (existingMember != null) {
      if (!org.memberEmails.contains(lowerEmail)) {
        await docRef.update({
          'memberEmails': FieldValue.arrayUnion([lowerEmail]),
        });
      }
      return JoinOrgResult(status: JoinStatus.approved, org: org);
    }

    // Not yet approved -> ensure a pending join request exists for admin review
    final existingRequest = org.pendingRequestByEmail(memberEmail);
    if (existingRequest == null) {
      final request = OrgJoinRequest(
        name: memberName,
        email: memberEmail,
        requestedAt: DateTime.now(),
      );
      await docRef.update({
        'pendingRequests': FieldValue.arrayUnion([request.toMap()]),
        'pendingEmails': FieldValue.arrayUnion([lowerEmail]),
      });
    }

    final updated = await docRef.get();
    final updatedOrg =
        Organisation.fromMap(Map<String, dynamic>.from(updated.data()!));
    return JoinOrgResult(status: JoinStatus.pending, org: updatedOrg);
  }

  // ── Admin approves a pending join request & shares Drive folder ────────────
  static Future<void> approveJoinRequest({
    required String orgId,
    required OrgJoinRequest request,
  }) async {
    final docRef = _db.collection(_collection).doc(orgId);
    final doc = await docRef.get();
    if (!doc.exists) throw Exception('Organisation not found.');

    final org = Organisation.fromMap(Map<String, dynamic>.from(doc.data()!));

    // Grant Google Drive folder writer access from the Admin's Drive session
    await DriveService.shareWithEmail(
      org.driveFolderId,
      request.email,
      role: 'writer',
    );

    final updatedRequests = org.pendingRequests
        .where((r) => r.email.toLowerCase() != request.email.toLowerCase())
        .toList();
    final updatedMembers = [...org.members];
    if (org.memberByEmail(request.email) == null) {
      updatedMembers.add(OrgMember(
        name: request.name,
        email: request.email,
        role: 'member',
        joinedAt: DateTime.now(),
      ));
    }

    await docRef.update({
      'members': updatedMembers.map((m) => m.toMap()).toList(),
      'memberEmails':
          updatedMembers.map((m) => m.email.toLowerCase()).toSet().toList(),
      'pendingRequests': updatedRequests.map((r) => r.toMap()).toList(),
      'pendingEmails':
          updatedRequests.map((r) => r.email.toLowerCase()).toSet().toList(),
    });
  }

  // ── Admin rejects or user cancels a pending join request ───────────────────
  static Future<void> removeJoinRequest({
    required String orgId,
    required String email,
  }) async {
    final docRef = _db.collection(_collection).doc(orgId);
    final doc = await docRef.get();
    if (!doc.exists) return;

    final org = Organisation.fromMap(Map<String, dynamic>.from(doc.data()!));
    final updatedRequests = org.pendingRequests
        .where((r) => r.email.toLowerCase() != email.toLowerCase())
        .toList();

    await docRef.update({
      'pendingRequests': updatedRequests.map((r) => r.toMap()).toList(),
      'pendingEmails':
          updatedRequests.map((r) => r.email.toLowerCase()).toSet().toList(),
    });
  }

  // ── Get Organisation by ID ─────────────────────────────────────────────────
  static Future<Organisation?> getOrg(String orgId) async {
    final doc = await _db.collection(_collection).doc(orgId).get();
    if (!doc.exists) return null;
    return Organisation.fromMap(Map<String, dynamic>.from(doc.data()!));
  }

  // ── Real-time stream of an Organisation ────────────────────────────────────
  static Stream<Organisation?> orgStream(String orgId) {
    return _db.collection(_collection).doc(orgId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return Organisation.fromMap(Map<String, dynamic>.from(snap.data()!));
    });
  }

  // ── Get live members stream ────────────────────────────────────────────────
  static Stream<List<OrgMember>> membersStream(String orgId) {
    return orgStream(orgId).map((org) => org?.members ?? []);
  }

  // ── Remove member (admin or member leaving) ────────────────────────────────
  static Future<void> removeMember({
    required String orgId,
    required String memberEmail,
  }) async {
    final docRef = _db.collection(_collection).doc(orgId);
    final doc = await docRef.get();
    if (!doc.exists) return;

    final org = Organisation.fromMap(Map<String, dynamic>.from(doc.data()!));

    if (DriveService.isReady && org.driveFolderId.isNotEmpty) {
      try {
        await DriveService.revokePermissionByEmail(
            org.driveFolderId, memberEmail);
      } catch (_) {}
    }

    final lower = memberEmail.toLowerCase();
    final updatedMembers =
        org.members.where((m) => m.email.toLowerCase() != lower).toList();

    await docRef.update({
      'members': updatedMembers.map((m) => m.toMap()).toList(),
      'memberEmails':
          updatedMembers.map((m) => m.email.toLowerCase()).toSet().toList(),
    });
  }

  // ── Admin resets or changes the Organisation password ──────────────────────
  static Future<void> resetOrgPassword({
    required String orgId,
    required String adminEmail,
    required String newPassword,
  }) async {
    final docRef = _db.collection(_collection).doc(orgId);
    final doc = await docRef.get();
    if (!doc.exists || doc.data() == null) {
      throw Exception('Organisation "$orgId" does not exist.');
    }

    final org = Organisation.fromMap(Map<String, dynamic>.from(doc.data()!));
    final lower = adminEmail.toLowerCase();
    final member = org.memberByEmail(adminEmail);
    final isAdmin =
        (member != null && member.isAdmin) || org.createdBy.toLowerCase() == lower;

    if (!isAdmin) {
      throw Exception(
          'Only an admin (${org.createdBy}) can reset the password for "${org.orgName}".');
    }

    await docRef.update({
      'passwordHash': _hashPasswordSalted(newPassword),
    });
  }

  // ── Save org session to SharedPreferences ─────────────────────────────────
  static Future<void> saveOrgSession({
    required String orgId,
    required String orgName,
    required String orgType,
    required String memberEmail,
    required String memberName,
    required String memberRole,
    required String driveFolderId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyOrgId, orgId);
    await prefs.setString(_keyOrgName, orgName);
    await prefs.setString(_keyOrgType, orgType);
    await prefs.setString(_keyMemberEmail, memberEmail);
    await prefs.setString(_keyMemberName, memberName);
    await prefs.setString(_keyMemberRole, memberRole);
    await prefs.setString(_keyDriveFolderId, driveFolderId);
  }

  // ── Get saved org session ─────────────────────────────────────────────────
  static Future<Map<String, String>?> getSavedOrgSession() async {
    final prefs = await SharedPreferences.getInstance();
    final orgId = prefs.getString(_keyOrgId);
    if (orgId == null) return null;
    return {
      'orgId': orgId,
      'orgName': prefs.getString(_keyOrgName) ?? '',
      'orgType': prefs.getString(_keyOrgType) ?? '',
      'memberEmail': prefs.getString(_keyMemberEmail) ?? '',
      'memberName': prefs.getString(_keyMemberName) ?? '',
      'memberRole': prefs.getString(_keyMemberRole) ?? 'member',
      'driveFolderId': prefs.getString(_keyDriveFolderId) ?? '',
    };
  }

  // ── Clear org session (sign out) ──────────────────────────────────────────
  static Future<void> clearOrgSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyOrgId);
    await prefs.remove(_keyOrgName);
    await prefs.remove(_keyOrgType);
    await prefs.remove(_keyMemberEmail);
    await prefs.remove(_keyMemberName);
    await prefs.remove(_keyMemberRole);
    await prefs.remove(_keyDriveFolderId);
  }

  static Future<bool> hasOrgSession() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyOrgId) != null;
  }

  // ── Indexed query for approved user organisations ──────────────────────────
  static Future<List<Organisation>> getUserOrganisations(String email) async {
    final lower = email.toLowerCase();
    final snapshot = await _db
        .collection(_collection)
        .where('memberEmails', arrayContains: lower)
        .get();

    return snapshot.docs
        .map((doc) => Organisation.fromMap(doc.data()))
        .toList();
  }

  // ── Indexed query for user's pending join requests ─────────────────────────
  static Future<List<Organisation>> getUserPendingOrganisations(
      String email) async {
    final lower = email.toLowerCase();
    final snapshot = await _db
        .collection(_collection)
        .where('pendingEmails', arrayContains: lower)
        .get();

    return snapshot.docs
        .map((doc) => Organisation.fromMap(doc.data()))
        .toList();
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../models/organisation.dart';
import 'drive_service.dart';

// ─────────────────────────────────────────────
//  ORG SERVICE
//  All Firestore operations for organisations
// ─────────────────────────────────────────────
class OrgService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;
  static const _collection = 'organisations';

  // SharedPrefs keys
  static const _keyOrgId = 'org_id';
  static const _keyOrgName = 'org_name';
  static const _keyOrgType = 'org_type';
  static const _keyMemberEmail = 'org_member_email';
  static const _keyMemberName = 'org_member_name';
  static const _keyMemberRole = 'org_member_role';
  static const _keyDriveFolderId = 'org_drive_folder_id';

  // ── Password hashing ───────────────────────────────────────────────────────
  static String _hashPassword(String password) {
    final bytes = utf8.encode(password);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  // ── Generate Org ID from name ──────────────────────────────────────────────
  // "MIT Engineering College" → "MIT_Engineering_College"
  static String generateOrgId(String orgName) {
    return orgName
        .trim()
        .replaceAll(RegExp(r'[^\w\s]'), '') // remove special chars
        .replaceAll(RegExp(r'\s+'), '_'); // spaces → underscores
  }

  // ── Check if Org ID already exists ────────────────────────────────────────
  static Future<bool> orgIdExists(String orgId) async {
    try {
      print("🔍 Checking Firestore for Org ID: $orgId");

      final doc = await _db.collection(_collection).doc(orgId).get();

      print("✅ Firestore query completed");
      print("📄 Document exists: ${doc.exists}");

      return doc.exists;
    } on FirebaseException catch (e) {
      print("❌ FIREBASE ERROR");
      print("Code: ${e.code}");
      print("Message: ${e.message}");
      rethrow;
    } catch (e) {
      print("❌ UNKNOWN ERROR: $e");
      rethrow;
    }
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

    // Double check ID is not taken
    if (await orgIdExists(orgId)) {
      throw Exception('Organisation ID "$orgId" is already taken.');
    }

    final org = Organisation(
      orgId: orgId,
      orgName: orgName,
      orgType: orgType,
      passwordHash: _hashPassword(password),
      passwordVisible: password,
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
    );

    await _db.collection(_collection).doc(orgId).set(org.toMap());
  }

// ── Join Organisation ──────────────────────────────────────────────────────
  static Future<Organisation> joinOrganisation({
    required String orgId,
    required String password,
    required String memberEmail,
    required String memberName,
  }) async {
    // 1. Check org exists
    final doc = await _db.collection(_collection).doc(orgId).get();

    if (!doc.exists) {
      throw Exception('Organisation "$orgId" does not exist.');
    }

    final Map<String, dynamic> data = Map<String, dynamic>.from(doc.data()!);
    final org = Organisation.fromMap(data);

    // 2. Verify password
    if (org.passwordHash != _hashPassword(password)) {
      throw Exception('Incorrect password. Please try again.');
    }

    // 3. Check if already a member
    final existing = org.memberByEmail(memberEmail);
    if (existing != null) {
      // Already a member — just return org (re-login)
      // Try to share folder if admin is logged in
      if (DriveService.isReady) {
        try {
          await DriveService.shareWithEmail(org.driveFolderId, memberEmail,
              role: 'writer');
        } catch (_) {}
      }
      return org;
    }

    // 4. Add new member to Firestore
    final newMember = OrgMember(
      name: memberName,
      email: memberEmail,
      role: 'member',
      joinedAt: DateTime.now(),
    );

    await _db.collection(_collection).doc(orgId).update({
      'members': FieldValue.arrayUnion([newMember.toMap()]),
    });

    // 5. Share folder with new member if Drive is ready (admin logged in)
    if (DriveService.isReady) {
      try {
        await DriveService.shareWithEmail(org.driveFolderId, memberEmail,
            role: 'writer');
      } catch (_) {}
    }

    // Return updated org
    final updated = await _db.collection(_collection).doc(orgId).get();
    final Map<String, dynamic> updatedData =
        Map<String, dynamic>.from(updated.data()!);
    return Organisation.fromMap(updatedData);
  }

  // ── Get Organisation by ID ─────────────────────────────────────────────────
  static Future<Organisation?> getOrg(String orgId) async {
    final doc = await _db.collection(_collection).doc(orgId).get();
    if (!doc.exists) return null;
    final orgData = Map<String, dynamic>.from(doc.data()!);
    return Organisation.fromMap(orgData);
  }

  // ── Get live members stream ────────────────────────────────────────────────
  static Stream<List<OrgMember>> membersStream(String orgId) {
    return _db.collection(_collection).doc(orgId).snapshots().map((snap) {
      if (!snap.exists) return [];
      final data = snap.data()!;
      final list = data['members'] as List<dynamic>? ?? [];
      return list
          .map((m) => OrgMember.fromMap(Map<String, dynamic>.from(m)))
          .toList();
    });
  }

  // ── Remove member (admin only) ─────────────────────────────────────────────
  static Future<void> removeMember({
    required String orgId,
    required String memberEmail,
  }) async {
    final doc = await _db.collection(_collection).doc(orgId).get();
    if (!doc.exists) return;

    final data = Map<String, dynamic>.from(doc.data()!);
    final org = Organisation.fromMap(data);

    final member = org.memberByEmail(memberEmail);
    if (member == null) return;

    await _db.collection(_collection).doc(orgId).update({
      'members': FieldValue.arrayRemove([member.toMap()]),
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

  // ── Check if session exists ───────────────────────────────────────────────
  static Future<bool> hasOrgSession() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyOrgId) != null;
  }

  static Future<List<Organisation>> getUserOrganisations(
  String email,
) async {
  final snapshot = await _db.collection(_collection).get();

  final List<Organisation> organisations = [];

  for (final doc in snapshot.docs) {
    final org = Organisation.fromMap(doc.data());

    final isMember = org.members.any(
      (m) => m.email.toLowerCase() == email.toLowerCase(),
    );

    if (isMember) {
      organisations.add(org);
    }
  }

  return organisations;
}

}

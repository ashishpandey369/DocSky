import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

// ─────────────────────────────────────────────
//  ORG MEMBER
// ─────────────────────────────────────────────
class OrgMember {
  final String name;
  final String email;
  final String role;       // 'admin' or 'member'
  final DateTime joinedAt;
  

  const OrgMember({
    required this.name,
    required this.email,
    
    required this.role,
    required this.joinedAt,
    
  });

  bool get isAdmin => role == 'admin';

  factory OrgMember.fromMap(Map<String, dynamic> map) {
    return OrgMember(
      name:     map['name'] as String? ?? 'Unknown',
      email:    map['email'] as String? ?? '',
      role:     map['role'] as String? ?? 'member',
      joinedAt: map['joinedAt'] != null
          ? (map['joinedAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'name':     name,
    'email':    email,
    'role':     role,
    'joinedAt': Timestamp.fromDate(joinedAt),
  };

  String get formattedJoinDate {
    return '${joinedAt.day} ${_month(joinedAt.month)} ${joinedAt.year}';
  }

  static String _month(int m) => [
    '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ][m];
}

// ─────────────────────────────────────────────
//  ORGANISATION
// ─────────────────────────────────────────────
class Organisation {
  final String orgId;
  final String orgName;
  final String orgType;
  final String passwordHash;
  final String passwordVisible;
  final String createdBy;
  final DateTime createdAt;
  final String driveFolderId;
  final List<OrgMember> members;

  const Organisation({
    required this.orgId,
    required this.orgName,
    required this.orgType,
    required this.passwordHash,
    required this.passwordVisible,
    required this.createdBy,
    required this.createdAt,
    required this.driveFolderId,
    required this.members,
  });

  factory Organisation.fromMap(Map<String, dynamic> map) {
    final membersList = (map['members'] as List<dynamic>? ?? [])
        .map((m) => OrgMember.fromMap(Map<String, dynamic>.from(m)))
        .toList();
    return Organisation(
      orgId:          map['orgId'] as String? ?? '',
      orgName:        map['orgName'] as String? ?? '',
      orgType:        map['orgType'] as String? ?? 'custom',
      passwordHash:   map['passwordHash'] as String? ?? '',
      passwordVisible: map['passwordVisible'] ?? '',
      createdBy:      map['createdBy'] as String? ?? '',
      createdAt:      map['createdAt'] != null
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      driveFolderId:  map['driveFolderId'] as String? ?? '',
      members:        membersList,
    );
  }

  Map<String, dynamic> toMap() => {
    'orgId':         orgId,
    'orgName':       orgName,
    'orgType':       orgType,
    'passwordHash':  passwordHash,
    'passwordVisible': passwordVisible,
    'createdBy':     createdBy,
    'createdAt':     Timestamp.fromDate(createdAt),
    'driveFolderId': driveFolderId,
    'members':       members.map((m) => m.toMap()).toList(),
  };

  OrgMember? memberByEmail(String email) {
    try {
      return members.firstWhere((m) => m.email == email);
    } catch (_) {
      return null;
    }
  }
}

// ─────────────────────────────────────────────
//  ORG TYPE
// ─────────────────────────────────────────────
enum OrgType { college, software, hardware, custom }

extension OrgTypeExt on OrgType {
  String get label {
    switch (this) {
      case OrgType.college:  return 'College';
      case OrgType.software: return 'Software Company';
      case OrgType.hardware: return 'Hardware Company';
      case OrgType.custom:   return 'Custom';
    }
  }

  String get value {
    switch (this) {
      case OrgType.college:  return 'college';
      case OrgType.software: return 'software';
      case OrgType.hardware: return 'hardware';
      case OrgType.custom:   return 'custom';
    }
  }

  IconData get icon {
    switch (this) {
      case OrgType.college:  return Icons.school_rounded;
      case OrgType.software: return Icons.computer_rounded;
      case OrgType.hardware: return Icons.precision_manufacturing_rounded;
      case OrgType.custom:   return Icons.tune_rounded;
    }
  }

  Color get color {
    switch (this) {
      case OrgType.college:  return AppColors.blue;
      case OrgType.software: return AppColors.teal;
      case OrgType.hardware: return AppColors.orange;
      case OrgType.custom:   return AppColors.purple;
    }
  }

  static OrgType fromValue(String v) {
    switch (v) {
      case 'college':  return OrgType.college;
      case 'software': return OrgType.software;
      case 'hardware': return OrgType.hardware;
      default:         return OrgType.custom;
    }
  }
}

extension OrgTypeColor on String {
  Color get orgTypeColor {
    switch (this) {
      case 'college':  return AppColors.blue;
      case 'software': return AppColors.teal;
      case 'hardware': return AppColors.orange;
      case 'custom':   return AppColors.purple;
      default:         return AppColors.blue;
    }
  }
}

// ─────────────────────────────────────────────
//  FOLDER STRUCTURES PER ORG TYPE
// ─────────────────────────────────────────────

// College — same as current AICTE
const List<Map<String, dynamic>> collegeFolders = [
  {'name': '01_Mandatory_Documents',
   'subs': ['Approval_Letters','Affiliation_Documents','NOC_Certificates','Trust_Deed']},
  {'name': '02_Faculty_Details',
   'subs': ['Appointment_Letters','Qualification_Certificates','Experience_Certificates','Aadhar_PAN_Copies']},
  {'name': '03_Infrastructure',
   'subs': ['Building_Plans','Lab_Details','Library_Records','Hostel_Records','Equipment_List']},
  {'name': '04_Student_Records',
   'subs': ['Admission_Data','Scholarship_Documents','Placement_Records','Attendance_Records']},
  {'name': '05_Financial_Documents',
   'subs': ['Audited_Statements','Fee_Structure','Endowment_Funds','Bank_Details']},
  {'name': '06_Compliance_Reports',
   'subs': ['Annual_Reports','EOA_Reports','Inspection_Reports','Grievance_Records']},
  {'name': '07_Student_Achievements',
   'subs': ['National_Awards','University_Ranks','Competition_Results','Sports_Achievements']},
  {'name': '08_Organised_Events',
   'subs': ['Seminars','Workshops','Cultural_Events','Technical_Fests','Guest_Lectures']},
];

// Software Company
const List<Map<String, dynamic>> softwareFolders = [
  {'name': '01_Company_Registration',
   'subs': ['Certificate_of_Incorporation','GST_Documents','PAN_Documents','MSME_Certificate']},
  {'name': '02_Employee_Records',
   'subs': ['Offer_Letters','Employment_Contracts','Salary_Slips','Appraisals']},
  {'name': '03_Project_Documents',
   'subs': ['Requirements','Design_Docs','Testing_Reports','Delivery_Docs']},
  {'name': '04_Client_Contracts',
   'subs': ['Agreements','NDAs','Invoices','Purchase_Orders']},
  {'name': '05_Financial_Records',
   'subs': ['Audited_Statements','Tax_Returns','Bank_Statements','Expense_Reports']},
  {'name': '06_Legal_Documents',
   'subs': ['Licenses','IP_Documents','Compliance_Certs','Trademarks']},
  {'name': '07_HR_Documents',
   'subs': ['HR_Policies','Leave_Records','Training_Docs','Exit_Documents']},
  {'name': '08_Technical_Docs',
   'subs': ['Architecture_Docs','API_Documentation','Deployment_Guides','Security_Docs']},
];

// Hardware Company
const List<Map<String, dynamic>> hardwareFolders = [
  {'name': '01_Company_Registration',
   'subs': ['Certificate_of_Incorporation','GST_Documents','Factory_License','MSME_Certificate']},
  {'name': '02_Employee_Records',
   'subs': ['Offer_Letters','Employment_Contracts','Salary_Slips','Appraisals']},
  {'name': '03_Product_Catalog',
   'subs': ['Product_Specifications','Design_Drawings','Prototype_Docs','BOM_Documents']},
  {'name': '04_Vendor_Contracts',
   'subs': ['Purchase_Orders','Supplier_Agreements','Delivery_Notes','Quotations']},
  {'name': '05_Manufacturing_Docs',
   'subs': ['Process_Documents','Production_Reports','Work_Instructions','Maintenance_Logs']},
  {'name': '06_Quality_Control',
   'subs': ['Test_Reports','Certifications','Inspection_Records','Non_Conformance_Reports']},
  {'name': '07_Financial_Records',
   'subs': ['Audited_Statements','Tax_Returns','Bank_Statements','Expense_Reports']},
  {'name': '08_Legal_Documents',
   'subs': ['Licenses','Patents','Compliance_Certs','Import_Export_Docs']},
];

// Custom — empty, user creates everything
const List<Map<String, dynamic>> customFolders = [];

// Get folders by org type
List<Map<String, dynamic>> getFoldersByType(String orgType) {
  switch (orgType) {
    case 'college':  return collegeFolders;
    case 'software': return softwareFolders;
    case 'hardware': return hardwareFolders;
    default:         return customFolders;
  }
}
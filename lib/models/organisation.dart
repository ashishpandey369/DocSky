import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'models.dart';

// ─────────────────────────────────────────────
//  ORG MEMBER
// ─────────────────────────────────────────────
class OrgMember {
  final String name;
  final String email;
  final String role; // 'admin' or 'member'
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
      name: map['name'] as String? ?? 'Unknown',
      email: map['email'] as String? ?? '',
      role: map['role'] as String? ?? 'member',
      joinedAt: map['joinedAt'] != null
          ? (map['joinedAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'role': role,
        'joinedAt': Timestamp.fromDate(joinedAt),
      };

  String get formattedJoinDate {
    return '${joinedAt.day} ${_month(joinedAt.month)} ${joinedAt.year}';
  }

  static String _month(int m) => [
        '',
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec'
      ][m];
}

// ─────────────────────────────────────────────
//  ORG JOIN REQUEST (pending admin approval)
// ─────────────────────────────────────────────
class OrgJoinRequest {
  final String name;
  final String email;
  final DateTime requestedAt;

  const OrgJoinRequest({
    required this.name,
    required this.email,
    required this.requestedAt,
  });

  factory OrgJoinRequest.fromMap(Map<String, dynamic> map) {
    return OrgJoinRequest(
      name: map['name'] as String? ?? 'Unknown',
      email: map['email'] as String? ?? '',
      requestedAt: map['requestedAt'] != null
          ? (map['requestedAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'requestedAt': Timestamp.fromDate(requestedAt),
      };

  String get formattedRequestDate {
    return '${requestedAt.day} ${OrgMember._month(requestedAt.month)} ${requestedAt.year}';
  }
}

// ─────────────────────────────────────────────
//  ORGANISATION
// ─────────────────────────────────────────────
class Organisation {
  final String orgId;
  final String orgName;
  final String orgType;
  final String passwordHash;
  final String createdBy;
  final DateTime createdAt;
  final String driveFolderId;
  final List<OrgMember> members;
  final List<String> memberEmails;
  final List<OrgJoinRequest> pendingRequests;
  final List<String> pendingEmails;

  const Organisation({
    required this.orgId,
    required this.orgName,
    required this.orgType,
    required this.passwordHash,
    required this.createdBy,
    required this.createdAt,
    required this.driveFolderId,
    required this.members,
    required this.memberEmails,
    this.pendingRequests = const [],
    this.pendingEmails = const [],
  });

  factory Organisation.fromMap(Map<String, dynamic> map) {
    final membersList = (map['members'] as List<dynamic>? ?? [])
        .map((m) => OrgMember.fromMap(Map<String, dynamic>.from(m)))
        .toList();
    final pendingList = (map['pendingRequests'] as List<dynamic>? ?? [])
        .map((r) => OrgJoinRequest.fromMap(Map<String, dynamic>.from(r)))
        .toList();

    final parsedMemberEmails = (map['memberEmails'] as List<dynamic>?)
            ?.map((e) => e.toString().toLowerCase())
            .toList() ??
        membersList.map((m) => m.email.toLowerCase()).toList();

    final parsedPendingEmails = (map['pendingEmails'] as List<dynamic>?)
            ?.map((e) => e.toString().toLowerCase())
            .toList() ??
        pendingList.map((r) => r.email.toLowerCase()).toList();

    return Organisation(
      orgId: map['orgId'] as String? ?? '',
      orgName: map['orgName'] as String? ?? '',
      orgType: map['orgType'] as String? ?? 'custom',
      passwordHash: map['passwordHash'] as String? ?? '',
      createdBy: map['createdBy'] as String? ?? '',
      createdAt: map['createdAt'] != null
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      driveFolderId: map['driveFolderId'] as String? ?? '',
      members: membersList,
      memberEmails: parsedMemberEmails,
      pendingRequests: pendingList,
      pendingEmails: parsedPendingEmails,
    );
  }

  Map<String, dynamic> toMap() => {
        'orgId': orgId,
        'orgName': orgName,
        'orgType': orgType,
        'passwordHash': passwordHash,
        'createdBy': createdBy,
        'createdAt': Timestamp.fromDate(createdAt),
        'driveFolderId': driveFolderId,
        'members': members.map((m) => m.toMap()).toList(),
        'memberEmails': members.map((m) => m.email.toLowerCase()).toList(),
        'pendingRequests': pendingRequests.map((r) => r.toMap()).toList(),
        'pendingEmails':
            pendingRequests.map((r) => r.email.toLowerCase()).toList(),
      };

  OrgMember? memberByEmail(String email) {
    final target = email.toLowerCase();
    for (final m in members) {
      if (m.email.toLowerCase() == target) return m;
    }
    return null;
  }

  OrgJoinRequest? pendingRequestByEmail(String email) {
    final target = email.toLowerCase();
    for (final r in pendingRequests) {
      if (r.email.toLowerCase() == target) return r;
    }
    return null;
  }
}

// ─────────────────────────────────────────────
//  ORG TYPE
// ─────────────────────────────────────────────
enum OrgType { college, software, hardware, custom }

extension OrgTypeExt on OrgType {
  String get label {
    switch (this) {
      case OrgType.college:
        return 'College';
      case OrgType.software:
        return 'Software Company';
      case OrgType.hardware:
        return 'Hardware Company';
      case OrgType.custom:
        return 'Custom';
    }
  }

  String get value {
    switch (this) {
      case OrgType.college:
        return 'college';
      case OrgType.software:
        return 'software';
      case OrgType.hardware:
        return 'hardware';
      case OrgType.custom:
        return 'custom';
    }
  }

  IconData get icon {
    switch (this) {
      case OrgType.college:
        return Icons.school_rounded;
      case OrgType.software:
        return Icons.computer_rounded;
      case OrgType.hardware:
        return Icons.precision_manufacturing_rounded;
      case OrgType.custom:
        return Icons.tune_rounded;
    }
  }

  Color get color {
    switch (this) {
      case OrgType.college:
        return AppColors.blue;
      case OrgType.software:
        return AppColors.teal;
      case OrgType.hardware:
        return AppColors.orange;
      case OrgType.custom:
        return AppColors.purple;
    }
  }

  static OrgType fromValue(String v) {
    switch (v) {
      case 'college':
        return OrgType.college;
      case 'software':
        return OrgType.software;
      case 'hardware':
        return OrgType.hardware;
      default:
        return OrgType.custom;
    }
  }
}

extension OrgTypeColor on String {
  Color get orgTypeColor {
    switch (this) {
      case 'college':
        return AppColors.blue;
      case 'software':
        return AppColors.teal;
      case 'hardware':
        return AppColors.orange;
      case 'custom':
        return AppColors.purple;
      default:
        return AppColors.blue;
    }
  }
}

// ─────────────────────────────────────────────
//  FOLDER STRUCTURES PER ORG TYPE
// ─────────────────────────────────────────────

const List<Map<String, dynamic>> collegeFolders = [
  {
    'name': '01_Mandatory_Documents',
    'subs': [
      'Approval_Letters',
      'Affiliation_Documents',
      'NOC_Certificates',
      'Trust_Deed'
    ]
  },
  {
    'name': '02_Faculty_Details',
    'subs': [
      'Appointment_Letters',
      'Qualification_Certificates',
      'Experience_Certificates',
      'Aadhar_PAN_Copies'
    ]
  },
  {
    'name': '03_Infrastructure',
    'subs': [
      'Building_Plans',
      'Lab_Details',
      'Library_Records',
      'Hostel_Records',
      'Equipment_List'
    ]
  },
  {
    'name': '04_Student_Records',
    'subs': [
      'Admission_Data',
      'Scholarship_Documents',
      'Placement_Records',
      'Attendance_Records'
    ]
  },
  {
    'name': '05_Financial_Documents',
    'subs': [
      'Audited_Statements',
      'Fee_Structure',
      'Endowment_Funds',
      'Bank_Details'
    ]
  },
  {
    'name': '06_Compliance_Reports',
    'subs': [
      'Annual_Reports',
      'EOA_Reports',
      'Inspection_Reports',
      'Grievance_Records'
    ]
  },
  {
    'name': '07_Student_Achievements',
    'subs': [
      'National_Awards',
      'University_Ranks',
      'Competition_Results',
      'Sports_Achievements'
    ]
  },
  {
    'name': '08_Organised_Events',
    'subs': [
      'Seminars',
      'Workshops',
      'Cultural_Events',
      'Technical_Fests',
      'Guest_Lectures'
    ]
  },
];

const List<Map<String, dynamic>> softwareFolders = [
  {
    'name': '01_Company_Registration',
    'subs': [
      'Certificate_of_Incorporation',
      'GST_Documents',
      'PAN_Documents',
      'MSME_Certificate'
    ]
  },
  {
    'name': '02_Employee_Records',
    'subs': [
      'Offer_Letters',
      'Employment_Contracts',
      'Salary_Slips',
      'Appraisals'
    ]
  },
  {
    'name': '03_Project_Documents',
    'subs': [
      'Requirements',
      'Design_Docs',
      'Testing_Reports',
      'Delivery_Docs'
    ]
  },
  {
    'name': '04_Client_Contracts',
    'subs': ['Agreements', 'NDAs', 'Invoices', 'Purchase_Orders']
  },
  {
    'name': '05_Financial_Records',
    'subs': [
      'Audited_Statements',
      'Tax_Returns',
      'Bank_Statements',
      'Expense_Reports'
    ]
  },
  {
    'name': '06_Legal_Documents',
    'subs': ['Licenses', 'IP_Documents', 'Compliance_Certs', 'Trademarks']
  },
  {
    'name': '07_HR_Documents',
    'subs': ['HR_Policies', 'Leave_Records', 'Training_Docs', 'Exit_Documents']
  },
  {
    'name': '08_Technical_Docs',
    'subs': [
      'Architecture_Docs',
      'API_Documentation',
      'Deployment_Guides',
      'Security_Docs'
    ]
  },
];

const List<Map<String, dynamic>> hardwareFolders = [
  {
    'name': '01_Company_Registration',
    'subs': [
      'Certificate_of_Incorporation',
      'GST_Documents',
      'Factory_License',
      'MSME_Certificate'
    ]
  },
  {
    'name': '02_Employee_Records',
    'subs': [
      'Offer_Letters',
      'Employment_Contracts',
      'Salary_Slips',
      'Appraisals'
    ]
  },
  {
    'name': '03_Product_Catalog',
    'subs': [
      'Product_Specifications',
      'Design_Drawings',
      'Prototype_Docs',
      'BOM_Documents'
    ]
  },
  {
    'name': '04_Vendor_Contracts',
    'subs': [
      'Purchase_Orders',
      'Supplier_Agreements',
      'Delivery_Notes',
      'Quotations'
    ]
  },
  {
    'name': '05_Manufacturing_Docs',
    'subs': [
      'Process_Documents',
      'Production_Reports',
      'Work_Instructions',
      'Maintenance_Logs'
    ]
  },
  {
    'name': '06_Quality_Control',
    'subs': [
      'Test_Reports',
      'Certifications',
      'Inspection_Records',
      'Non_Conformance_Reports'
    ]
  },
  {
    'name': '07_Financial_Records',
    'subs': [
      'Audited_Statements',
      'Tax_Returns',
      'Bank_Statements',
      'Expense_Reports'
    ]
  },
  {
    'name': '08_Legal_Documents',
    'subs': ['Licenses', 'Patents', 'Compliance_Certs', 'Import_Export_Docs']
  },
];

const List<Map<String, dynamic>> customFolders = [];

List<Map<String, dynamic>> getFoldersByType(String orgType) {
  switch (orgType) {
    case 'college':
      return collegeFolders;
    case 'software':
      return softwareFolders;
    case 'hardware':
      return hardwareFolders;
    default:
      return customFolders;
  }
}

const List<AicteFolder> softwareStructure = [
  AicteFolder(
    folderName: '01_Company_Registration',
    displayName: 'Company Registration',
    description: 'Incorporation, GST, PAN & MSME',
    icon: Icons.apartment_rounded,
    color: AppColors.blue,
    subFolders: [
      'Certificate_of_Incorporation',
      'GST_Documents',
      'PAN_Documents',
      'MSME_Certificate'
    ],
  ),
  AicteFolder(
    folderName: '02_Employee_Records',
    displayName: 'Employee Records',
    description: 'Offers, contracts, slips & appraisals',
    icon: Icons.badge_rounded,
    color: AppColors.indigo,
    subFolders: [
      'Offer_Letters',
      'Employment_Contracts',
      'Salary_Slips',
      'Appraisals'
    ],
  ),
  AicteFolder(
    folderName: '03_Project_Documents',
    displayName: 'Project Documents',
    description: 'Requirements, design & testing',
    icon: Icons.code_rounded,
    color: AppColors.teal,
    subFolders: [
      'Requirements',
      'Design_Docs',
      'Testing_Reports',
      'Delivery_Docs'
    ],
  ),
  AicteFolder(
    folderName: '04_Client_Contracts',
    displayName: 'Client Contracts',
    description: 'Agreements, NDAs & invoices',
    icon: Icons.handshake_rounded,
    color: AppColors.orange,
    subFolders: ['Agreements', 'NDAs', 'Invoices', 'Purchase_Orders'],
  ),
  AicteFolder(
    folderName: '05_Financial_Records',
    displayName: 'Financial Records',
    description: 'Audits, tax returns & statements',
    icon: Icons.account_balance_rounded,
    color: AppColors.purple,
    subFolders: [
      'Audited_Statements',
      'Tax_Returns',
      'Bank_Statements',
      'Expense_Reports'
    ],
  ),
  AicteFolder(
    folderName: '06_Legal_Documents',
    displayName: 'Legal Documents',
    description: 'Licenses, IP, compliance & trademarks',
    icon: Icons.gavel_rounded,
    color: AppColors.red,
    subFolders: ['Licenses', 'IP_Documents', 'Compliance_Certs', 'Trademarks'],
  ),
  AicteFolder(
    folderName: '07_HR_Documents',
    displayName: 'HR Documents',
    description: 'Policies, leave, training & exit',
    icon: Icons.people_alt_rounded,
    color: AppColors.green,
    subFolders: [
      'HR_Policies',
      'Leave_Records',
      'Training_Docs',
      'Exit_Documents'
    ],
  ),
  AicteFolder(
    folderName: '08_Technical_Docs',
    displayName: 'Technical Docs',
    description: 'Architecture, APIs & security',
    icon: Icons.dns_rounded,
    color: Color(0xFF00BCD4),
    subFolders: [
      'Architecture_Docs',
      'API_Documentation',
      'Deployment_Guides',
      'Security_Docs'
    ],
  ),
];

const List<AicteFolder> hardwareStructure = [
  AicteFolder(
    folderName: '01_Company_Registration',
    displayName: 'Company Registration',
    description: 'Incorporation, GST & factory license',
    icon: Icons.apartment_rounded,
    color: AppColors.blue,
    subFolders: [
      'Certificate_of_Incorporation',
      'GST_Documents',
      'Factory_License',
      'MSME_Certificate'
    ],
  ),
  AicteFolder(
    folderName: '02_Employee_Records',
    displayName: 'Employee Records',
    description: 'Offers, contracts, slips & appraisals',
    icon: Icons.badge_rounded,
    color: AppColors.indigo,
    subFolders: [
      'Offer_Letters',
      'Employment_Contracts',
      'Salary_Slips',
      'Appraisals'
    ],
  ),
  AicteFolder(
    folderName: '03_Product_Catalog',
    displayName: 'Product Catalog',
    description: 'Specs, drawings, prototypes & BOM',
    icon: Icons.memory_rounded,
    color: AppColors.orange,
    subFolders: [
      'Product_Specifications',
      'Design_Drawings',
      'Prototype_Docs',
      'BOM_Documents'
    ],
  ),
  AicteFolder(
    folderName: '04_Vendor_Contracts',
    displayName: 'Vendor Contracts',
    description: 'POs, suppliers & quotations',
    icon: Icons.local_shipping_rounded,
    color: AppColors.teal,
    subFolders: [
      'Purchase_Orders',
      'Supplier_Agreements',
      'Delivery_Notes',
      'Quotations'
    ],
  ),
  AicteFolder(
    folderName: '05_Manufacturing_Docs',
    displayName: 'Manufacturing Docs',
    description: 'Processes, production & maintenance',
    icon: Icons.precision_manufacturing_rounded,
    color: Color(0xFF7C3AED),
    subFolders: [
      'Process_Documents',
      'Production_Reports',
      'Work_Instructions',
      'Maintenance_Logs'
    ],
  ),
  AicteFolder(
    folderName: '06_Quality_Control',
    displayName: 'Quality Control',
    description: 'Testing, certifications & inspections',
    icon: Icons.verified_rounded,
    color: AppColors.green,
    subFolders: [
      'Test_Reports',
      'Certifications',
      'Inspection_Records',
      'Non_Conformance_Reports'
    ],
  ),
  AicteFolder(
    folderName: '07_Financial_Records',
    displayName: 'Financial Records',
    description: 'Audits, tax returns & statements',
    icon: Icons.account_balance_rounded,
    color: AppColors.purple,
    subFolders: [
      'Audited_Statements',
      'Tax_Returns',
      'Bank_Statements',
      'Expense_Reports'
    ],
  ),
  AicteFolder(
    folderName: '08_Legal_Documents',
    displayName: 'Legal Documents',
    description: 'Licenses, patents & compliance',
    icon: Icons.gavel_rounded,
    color: AppColors.red,
    subFolders: [
      'Licenses',
      'Patents',
      'Compliance_Certs',
      'Import_Export_Docs'
    ],
  ),
];

List<AicteFolder> getAicteStructureByOrgType(String orgType) {
  switch (orgType) {
    case 'college':
      return officialStructure;
    case 'software':
      return softwareStructure;
    case 'hardware':
      return hardwareStructure;
    default:
      return const [];
  }
}

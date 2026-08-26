class StaffModel {
  final String id;
  final String name;
  final String username;
  final String password;
  final int jobCount;
  final int processCount; // ⚡ DITAMBAHKAN

  StaffModel({
    required this.id,
    required this.name,
    required this.username,
    required this.password,
    this.jobCount = 0,
    this.processCount = 0, // ⚡ DITAMBAHKAN
  });

  factory StaffModel.fromMap(Map<String, dynamic> map) {
    return StaffModel(
      id: map['id'].toString(),
      name: map['name'] ?? '',
      username: map['username'] ?? '',
      password: map['password'] ?? '',
      jobCount: (map['job_count'] as num?)?.toInt() ?? 0,
      processCount: (map['process_count'] as num?)?.toInt() ?? 0, // ⚡ DITAMBAHKAN
    );
  }
}

class ClientModel {
  final String id;
  final String name;
  final String username;
  final String password;
  final int jobCount;
  final int processCount; 

  ClientModel({
    required this.id,
    required this.name,
    required this.username,
    required this.password,
    this.jobCount = 0,
    this.processCount = 0, 
  });

  factory ClientModel.fromMap(Map<String, dynamic> map) {
    return ClientModel(
      id: map['id'].toString(),
      name: map['name'] ?? '',
      username: map['username'] ?? '',
      password: map['password'] ?? '',
      jobCount: (map['job_count'] as num?)?.toInt() ?? 0,
      processCount: (map['process_count'] as num?)?.toInt() ?? 0, // ⚡ DITAMBAHKAN
    );
  }
}
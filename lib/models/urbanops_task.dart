class UrbanOpsTask {
  final int id;
  final String name;
  final String description;
  final TaskType type;

  UrbanOpsTask({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
  });

  factory UrbanOpsTask.fromJson(Map<String, dynamic> json) {
    return UrbanOpsTask(
      id: json['id'],
      name: json['name'],
      description: json['description'],
      type: TaskType.fromJson(json['type']),
    );
  }
}

class TaskType {
  final int id;
  final String name;

  TaskType({
    required this.id,
    required this.name,
  });

  factory TaskType.fromJson(Map<String, dynamic> json) {
    return TaskType(
      id: json['id'],
      name: json['name'],
    );
  }
}
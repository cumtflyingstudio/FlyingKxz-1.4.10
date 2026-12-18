import 'course_data.dart';

// One displayed rectangle per contiguous run. Keep original records for
// week-local deletion, including redundant rows written by older pickers.
Map<CourseData, List<CourseData>> courseBlocks(List<CourseData> week) {
  final groups = <String, List<CourseData>>{};
  for (final c in week) {
    if (c.groupId != null) groups.putIfAbsent(c.groupId!, () => []).add(c);
  }
  final result = Map<CourseData, List<CourseData>>.identity();
  for (final group in groups.values) {
    final columns = <CourseData, List<CourseData>>{};
    group.sort((a, b) => b.durationNum!.compareTo(a.durationNum!));
    for (final c in group) {
      final parent = columns.keys.where((p) =>
          sameCourseFields(p, c) &&
          p.weekNum == c.weekNum &&
          p.lessonNum! <= c.lessonNum! &&
          p.lessonNum! + p.durationNum! >= c.lessonNum! + c.durationNum!);
      columns.putIfAbsent(parent.isEmpty ? c : parent.first, () => []).add(c);
    }
    final ordered = columns.keys.toList()
      ..sort((a, b) => a.weekNum!.compareTo(b.weekNum!));
    final runs = <List<CourseData>>[];
    for (final c in ordered) {
      final adjacent = runs.where((run) =>
          run.last.weekNum! + 1 == c.weekNum &&
          run.last.lessonNum == c.lessonNum &&
          run.last.durationNum == c.durationNum &&
          sameCourseFields(run.last, c));
      if (adjacent.isEmpty) {
        runs.add([c]);
      } else {
        adjacent.first.add(c);
      }
    }
    for (final run in runs) {
      final members = [for (final c in run) ...columns[c]!];
      for (final c in members) {
        result[c] = members;
      }
    }
  }
  return result;
}

bool sameCourseFields(CourseData a, CourseData b) =>
    a.title == b.title &&
    a.teacher == b.teacher &&
    a.location == b.location &&
    a.credit == b.credit &&
    a.remark == b.remark;

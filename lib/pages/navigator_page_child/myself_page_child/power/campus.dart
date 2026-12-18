class Campus {
  final String label, aid, areaId, area, hint;
  final Map<String, String> buildings;
  const Campus(
      this.label, this.aid, this.areaId, this.area, this.hint, this.buildings);
  static const nanhu =
      Campus('南湖校区', '0030000000002501', '1', '中国矿业大学', '如 S3B405 或 L2-3-501', {
    '兰梅': '14',
    '松竹': '12',
    '桃苑': '11',
    '杏苑': '13',
    '南湖体育馆': '571',
    '用电单位': '614',
  });
  static const wenchang =
      Campus('文昌校区', '0030000000002502', '22', '中国矿业大学文昌校区', '楼号+房间号，如 8101', {
    '科创10': '221',
    '外招3楼': '349',
    '行健楼': '311',
    '学01楼': '354',
    '学02楼': '214',
    '学03楼': '355',
    '学04楼': '189',
    '学05楼': '190',
    '学06楼': '191',
    '学07楼': '192',
    '学08楼': '181',
    '学10楼': '356',
    '学13楼': '318',
    '学14楼': '319',
    '学15楼': '320',
    '学16楼': '321',
    '学17楼': '1',
    '学33楼': '357',
    '学34楼': '384',
  });
  static const all = [nanhu, wenchang];
  static String? normalize(String? name) => name == '研梅' ? '兰梅' : name;
  static Campus of(String? building) =>
      wenchang.buildings.containsKey(building) ? wenchang : nanhu;
  Iterable<String> search(String query) => buildings.keys.where((name) =>
      name.contains(query.trim()) ||
      (name == '兰梅' && '研梅'.contains(query.trim())));
  Map<String, dynamic> request(String account, String building, String room) {
    final name = normalize(building)!;
    if (!buildings.containsKey(name) || room.trim().isEmpty)
      throw ArgumentError('请检查校区、宿舍楼和大寝号');
    return {
      'query_elec_roominfo': {
        'aid': aid,
        'account': account,
        'room': {'roomid': room, 'room': room},
        'floor': {'floorid': '', 'floor': ''},
        'area': {'area': areaId, 'areaname': area},
        'building': {'buildingid': buildings[name], 'building': name}
      }
    };
  }
}

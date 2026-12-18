// Modified by changan0617. See docs/campus-flow.md.
import 'dart:ui';

class CourseColor{
  static Map<String,Color> c = {};
  static int _curIndex = 0;
  static const _colorLessonCard = [
    Color(0xFF34A8B5), Color(0xFFCC8B65), Color(0xFF58B892),
    Color(0xFF608CE0), Color(0xFFD29091), Color(0xFF8684D8),
  ];
  CourseColor(String str){
    if(!c.containsKey(str)){
      c[str] = _colorLessonCard[_curIndex++ % _colorLessonCard.length];
    }
  }
  //CourseColor.fromStr("English")返回English的色彩
  static Color fromStr(String? str){
    if(str==null)return _colorLessonCard.first;
    return c.putIfAbsent(str,()=>_colorLessonCard[_curIndex++ % _colorLessonCard.length]);
  }
}
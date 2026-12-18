import 'package:flying_kxz/cumt/service_rules.dart';

String scoreScript(String move) {
  if (!const ['read', 'first', 'next'].contains(move)) throw ArgumentError();
  final selectors = ServiceRules.pager?['selectors'];
  String id(String name, String fallback) => selectors?[name] ?? fallback;
  return '''
  (() => {
    if(location.hostname!=='jwxt.cumt.edu.cn'||!location.pathname.startsWith('/jwglxt/cjcx/'))return {error:true};
    const q=s=>document.querySelector(s),grid=q('${id('grid', '#tabGrid')}'),load=q('${id('loading', '#load_tabGrid')}');
    if(!grid || (load && load.getClientRects().length))return {};
    const active=e=>!!e && !e.matches('.ui-state-disabled,.disabled,[disabled],[aria-disabled="true"]');
    const next=q('${id('nextPage', '#next_pager')}'),first=q('${id('firstPage', '#first_pager')}');
    if('$move'!=='read'){
      const button='$move'==='first'?first:next;
      if(!active(button))return {error:true};
      button.click();return {};
    }
    const number=Number(q('#pager .ui-pg-input')?.value)||null;
    const total=Number(q('#sp_1_pager')?.textContent)||null;
    if(total && number && number<total && !active(next))return {};
    return {html:grid.outerHTML,number,first:active(first),next:active(next)};
  })()
  ''';
}

// Modified by changan0617. See docs/campus-flow.md.
import 'package:flying_kxz/cumt/service_rules.dart';
import 'dart:convert';
import 'campus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flying_kxz/ui/toast.dart';
import 'package:flying_kxz/ui/webview_inapp.dart';

import '../../../../model/prefs.dart';
import '../../../../util/logger/log.dart';

void toPowerChargePage(BuildContext context) {
  Navigator.push(
      context, CupertinoPageRoute(builder: (context) => PowerChargePage()));
  Logger.log("PowerCharge", "进入");
}

class PowerChargePage extends StatefulWidget {
  final bool card;
  const PowerChargePage({Key? key, this.card = false}) : super(key: key);

  @override
  State<PowerChargePage> createState() => _PowerChargePageState();
}

class _PowerChargePageState extends State<PowerChargePage> {
  InAppWebViewController? web;
  bool filling = false;
  Future<void> fill() async {
    final name = Campus.normalize(Prefs.powerBuilding),
        room = Prefs.powerRoomid;
    if (name == null || room == null || room.isEmpty) {
      showToast('请先绑定宿舍');
      return;
    }
    final campus = Campus.of(name);
    if (!campus.buildings.containsKey(name)) return;
    setState(() => filling = true);
    try {
      for (int i = 0; i < 36 && mounted; i++) {
        final result = await web?.evaluateJavascript(source: '''
        (() => {
          if(location.origin!=='https://yktm.cumt.edu.cn'||location.pathname.toLowerCase()!=='/web/common/checkele.html')return 'other';
          const q=s=>document.querySelector(s),text=e=>e?.textContent.trim();
          const system=document.getElementById(${jsonEncode(campus.aid)});
          if(system && system.getClientRects().length && !system.dataset.flowPicked){
            system.dataset.flowPicked='1';system.click();return 'wait';
          }
          function choose(id,value){
            const label=q('#'+id+'span');
            if(text(label)===value)return true;
            const option=[...document.querySelectorAll('#'+id+'ul li')].find(e=>text(e)===value);
            if(option && !option.dataset.flowPicked){option.dataset.flowPicked='1';option.click();}
            else if(!option && label && !label.dataset.flowOpened){label.dataset.flowOpened='1';label.click();}
            return false;
          }
          if(!choose('area',${jsonEncode(campus.area)})||!choose('building',${jsonEncode(name)}))return 'wait';
          const input=q('#inputroomid');
          if(!input)return 'wait';
          input.value=${jsonEncode(room)};
          for(const type of ['input','change','blur'])input.dispatchEvent(new Event(type,{bubbles:true}));
          return 'done';
        })()
        ''');
        if (result == 'done') {
          showToast('已填入大寝号，请核对校区、楼栋和房间后自行确认');
          return;
        }
        if (result == 'other') {
          showToast('请先进入缴电费页面');
          return;
        }
        await Future.delayed(const Duration(milliseconds: 300));
      }
      if (mounted) showToast('未识别完整地址，请手动选择，长按填入宿舍复制大寝号');
    } catch (_) {
      if (mounted) showToast('请手动填写宿舍信息');
    } finally {
      if (mounted) setState(() => filling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    return FlyWebViewInApp(
        initialUrl: 'https://yktm.cumt.edu.cn/plat/shouyeUser',
        title: card ? '校园卡充值' : '电费充值',
        autoLogin: true,
        onWebViewCreated: (c) => web = c,
        actions:[FlyWebViewAction(iconData:Icons.near_me_outlined,onPressed:()async{
          final c=web;
          if(c!=null)await navigate(c,card);
        })],
        stackChildren: card
            ? []
            : [
                Positioned(
                    bottom: 24,
                    right: 14,
                    child: GestureDetector(
                        onLongPress: () async {
                          if (Prefs.powerRoomid != null) {
                            await Clipboard.setData(
                                ClipboardData(text: Prefs.powerRoomid!));
                            showToast('已复制大寝号');
                          }
                        },
                        child: FilledButton.icon(
                            icon: const Icon(Icons.home_outlined),
                            label: Text(filling ? '填写中…' : '填入宿舍'),
                            onPressed: filling ? null : fill)))
              ],
        onLoadStop: (c, url) async {
          if (url.host != 'yktm.cumt.edu.cn' || !url.path.startsWith('/plat/'))
            return;
          if(ServiceRules.manual(card)){
            showToast('当前规则建议手动选择服务，也可点右上角箭头导航');
            return;
          }
          await navigate(c,card);
        });
  }
  Future<void> navigate(InAppWebViewController c,bool card)async{
          final label = card ? '卡片充值' : '缴电费';
          for (int i = 0; i < 16 && mounted; i++) {
            final ok = await c.evaluateJavascript(source: '''
            (() => {
              if(location.origin!=='https://yktm.cumt.edu.cn'||!location.pathname.startsWith('/plat/'))return true;
              const e=[...document.querySelectorAll('a,span,div,p')].find(el=>el.getClientRects().length && el.textContent.trim()==='$label');
              if(!e)return false;
              e.click();return true;
            })()
          ''');
            if (ok == true) return;
            await Future.delayed(const Duration(milliseconds: 350));
          }
          if (mounted) showToast('请手动选择「$label」');
  }
}

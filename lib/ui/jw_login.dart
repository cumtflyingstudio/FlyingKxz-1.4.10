import 'dart:convert';
import '../model/prefs.dart';

class JwLogin {
  static const host = 'jwxt.cumt.edu.cn';
  static const path = '/jwglxt/xtgl/login_slogin.html';

  // RSA blocks encoded as Base64 (including unpadded and wrapped values).
  static bool looksEncrypted(String value) {
    final s = value.replaceAll(RegExp(r'\s'), '');
    if (s.length < 86 || !RegExp(r'^[A-Za-z0-9+/_-]+=*$').hasMatch(s)) {
      return false;
    }
    final n = s.replaceAll('=', '').length;
    return const [86, 171, 256, 342, 512, 683].contains(n) ||
        (n >= 128 && n % 128 == 0 && RegExp(r'^[a-fA-F0-9]+$').hasMatch(s));
  }

  static Future<bool> cleanCache() async {
    if (!looksEncrypted(Prefs.passwordJw ?? '')) return false;
    await Prefs.clearJwPassword();
    return true;
  }

  static String script(String? user, String? password) {
    final safe =
        password != null && !looksEncrypted(password) ? password : null;
    return setup + '(' + jsonEncode(user) + ',' + jsonEncode(safe) + ');';
  }

  static const setup = r"""
(function(user, saved) {
  if (window !== window.top || location.hostname !== 'jwxt.cumt.edu.cn' ||
      location.pathname !== '/jwglxt/xtgl/login_slogin.html' ||
      window.__kxzJwInstalled) return;
  const id = key => document.getElementById(key);
  const account = id('yhm'), field = id('mm');
  if (!field || !account || !id('dl')) return;
  window.__kxzJwInstalled = true;
  function encrypted(value) {
    const s = value.replace(/\s/g, '');
    const n = s.replace(/=+$/, '').length;
    return (/^[A-Za-z0-9+/_-]+=*$/.test(s) &&
            [86,171,256,342,512,683].includes(n)) ||
           (n >= 128 && n % 128 === 0 && /^[a-fA-F0-9]+$/.test(s));
  }
  if (!account.value && user) account.value = user;
  if (encrypted(field.value)) field.value = '';
  if (field.type === 'text') field.type = 'password';
  if (!field.value && saved && account.value === user) field.value = saved;

  function beforeLogin(e) {
    const input = id('mm'), name = id('yhm');
    if (!input || !name) return;
    const value = input.value;
    if (encrypted(value)) {
      // A submit following a valid click may already contain the site's RSA
      // result. Never modify that request or save its payload.
      if (e.type === 'submit') return;
      e.preventDefault();
      e.stopImmediatePropagation();
      input.value = '';
      input.type = 'password';
      input.focus();
      window.flutter_inappwebview.callHandler('inputValueHandler', '', '');
      return;
    }
    if (value && name.value) {
      window.flutter_inappwebview.callHandler('inputValueHandler', name.value, value);
    }
  }
  window.addEventListener('click', e => {
    const button = id('dl');
    if (button && button.contains(e.target)) beforeLogin(e);
  }, true);
  window.addEventListener('keydown', e => {
    if (e.key === 'Enter' && e.target.form && e.target.form === id('mm')?.form)
      beforeLogin(e);
  }, true);
  window.addEventListener('submit', e => {
    if (e.target === id('mm')?.form) beforeLogin(e);
  }, true);
})
""";
}

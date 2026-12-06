class_name ShareBridge
extends RefCounted
## Web side of the trophy share (roadmap A1): hands the PNG to the browser as a File ahead of time, then shares
## or downloads it in ONE synchronous eval at the tap (navigator.share needs a recent user gesture, so nothing
## async may sit between the tap and the call). Outside the Web every method is a harmless no-op.
## Browser state lives in window.__trophyShare = {file, text, result}; result is "" -> "pending" -> "shared" |
## "downloaded" | "cancelled" | "failed".

const RESULT_PENDING: String = "pending"
const RESULT_SHARED: String = "shared"
const RESULT_DOWNLOADED: String = "downloaded"
const RESULT_CANCELLED: String = "cancelled"
const RESULT_FAILED: String = "failed"

const JS_STAGE: String = """
(function () {
  var bin = atob(%s);
  var bytes = new Uint8Array(bin.length);
  for (var i = 0; i < bin.length; i++) { bytes[i] = bin.charCodeAt(i); }
  window.__trophyShare = {file: new File([bytes], %s, {type: 'image/png'}), text: %s, result: ''};
  return true;
})()
"""

const JS_TRIGGER: String = """
(function () {
  var s = window.__trophyShare;
  if (!s) { return 'none'; }
  var f = s.file;
  function download() {
    try {
      var u = URL.createObjectURL(f);
      var a = document.createElement('a');
      a.href = u; a.download = f.name; a.style.display = 'none';
      document.body.appendChild(a); a.click(); document.body.removeChild(a);
      setTimeout(function () { URL.revokeObjectURL(u); }, %d);
      s.result = 'downloaded';
    } catch (e) { s.result = 'failed'; }
  }
  var can = false;
  try { can = !!(navigator.share && navigator.canShare && navigator.canShare({files: [f]})); } catch (e) { can = false; }
  if (!can) { download(); return 'download'; }
  s.result = 'pending';
  try {
    navigator.share({files: [f], text: s.text}).then(function () { s.result = 'shared'; }, function (e) {
      if (e && e.name === 'AbortError') { s.result = 'cancelled'; } else { download(); }
    });
  } catch (e) { download(); }
  return 'share';
})()
"""

const JS_RELEASE: String = "window.__trophyShare = null; window.__trophyB64 = null; true"


static func available() -> bool:
	return OS.has_feature("web")


## window.location.origin + pathname ("" when not on the Web or the browser answers nothing).
static func page_url() -> String:
	if not available():
		return ""
	var value: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
	return str(value) if value != null else ""


## Builds the File in the page. Returns false when the PNG is empty or not on the Web.
static func stage(png: PackedByteArray, file_name: String, text: String) -> bool:
	if not available() or png.is_empty():
		return false
	var code: String = JS_STAGE % [JSON.stringify(Marshalls.raw_to_base64(png)), JSON.stringify(file_name), JSON.stringify(text)]
	return bool(JavaScriptBridge.eval(code, true))


## Call straight from the button's pressed handler. Returns "share", "download" or "none".
static func trigger(url_revoke_delay_s: float) -> String:
	if not available():
		return "none"
	return str(JavaScriptBridge.eval(JS_TRIGGER % int(url_revoke_delay_s * 1000.0), true))


## Current window.__trophyShare.result ("" before any tap).
static func result() -> String:
	if not available():
		return ""
	var value: Variant = JavaScriptBridge.eval("window.__trophyShare ? window.__trophyShare.result : ''", true)
	return str(value) if value != null else ""


static func release() -> void:
	if available():
		JavaScriptBridge.eval(JS_RELEASE, true)

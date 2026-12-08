// Reopen a saved GeniE model and verify that a named set exists.
// Edit SET_NAME before use if the set is not windSurface.
// Usage: GenieRuntime --filename model.gnx --com verify_set.js --save=false --exit > verify.log
var SET_NAME = "windSurface";
print("VERIFY_START");
var s = null;
for (var o in ModelObjects) {
  if (o.supportsType(typeSet)) {
    var nm = "" + o.name;
    if (nm == SET_NAME) { s = o; }
  }
}
if (s == null) {
  print("SET_MISSING name=" + SET_NAME);
} else {
  var cnt = 0;
  for (var m in s) {
    var mn = "" + m.name;
    print("MEM|" + mn);
    cnt++;
  }
  print("SET_FOUND name=" + SET_NAME + " count=" + cnt);
}
print("VERIFY_END");

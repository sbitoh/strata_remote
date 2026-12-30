/// 数值格式化：整数原样，小数保留一位，空值显示 -
String fmt(dynamic v) {
  if (v == null) return '-';
  if (v is int) return v.toString();
  if (v is num) return v.toStringAsFixed(1);
  return v.toString();
}
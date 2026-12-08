/// Cameroon phone numbers as typed on screen 1.2: 9 digits after +237,
/// starting with 6 (mobile) or 2 (fixed). The server checks again.
abstract final class CmPhone {
  static const length = 9;

  /// Keeps the digits a user may type for the local part (at most 9).
  /// Accepts pasted forms like "+237 6 77…" or "00237…".
  static String digits(String input) {
    var d = input.replaceAll(RegExp(r'\D'), '');
    if (d.length > length && d.startsWith('00237')) d = d.substring(5);
    if (d.length > length && d.startsWith('237')) d = d.substring(3);
    return d.length > length ? d.substring(0, length) : d;
  }

  static bool isValid(String digits) => digits.length == length && (digits[0] == '6' || digits[0] == '2');

  /// "677451289" → "6 77 45 12 89" (also for partial input).
  static String format(String digits) {
    final b = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i == 1 || (i > 1 && i.isOdd)) b.write(' ');
      b.write(digits[i]);
    }
    return b.toString();
  }

  /// "+237677451289" → "+237 6 77 45 12 89"; other numbers unchanged.
  static String display(String e164) =>
      e164.startsWith('+237') && e164.length == 13 ? '+237 ${format(e164.substring(4))}' : e164;

  /// The operator the number was first assigned to, as a hint only
  /// (numbers can move between operators).
  static String? operator(String digits) {
    if (digits.length < 3) return null;
    final p = int.parse(digits.substring(0, 3));
    if (digits[0] == '2') return 'Camtel';
    if ((p >= 650 && p <= 654) || (p >= 670 && p <= 679) || (p >= 680 && p <= 684)) return 'MTN';
    if ((p >= 655 && p <= 659) || (p >= 690 && p <= 699) || (p >= 685 && p <= 689)) return 'Orange';
    if (p >= 660 && p <= 669) return 'Nexttel';
    if (p >= 620 && p <= 629) return 'Camtel';
    return null;
  }
}

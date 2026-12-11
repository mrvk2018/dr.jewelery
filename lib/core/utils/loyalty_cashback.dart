/// Кешбэк от оплаченной суммы изделий, без доставки.
/// 100 000 ₩ → 1.5%, 500 000 ₩ → 3%, 1 000 000 ₩ → 5%, 5 000 000 ₩ → 7%.
int loyaltyCashbackKrw(int productsPaidKrw) {
  if (productsPaidKrw < 100000) return 0;
  final rate = productsPaidKrw >= 5000000
      ? 0.07
      : productsPaidKrw >= 1000000
          ? 0.05
          : productsPaidKrw >= 500000
              ? 0.03
              : 0.015;
  return (productsPaidKrw * rate).round();
}

---
name: acme-money
description: Monetary amounts: the money type, currencies and rounding rules of the platform. Use when prices, totals or other amounts of money are stored or calculated.
---

# Acme money

Represent money only as `AcmeMoney` from `com.acme.commons.money`, always with a currency: `AcmeMoney.of(amount, "CHF")`. Never `double`, `float`, `int` or a bare `BigDecimal` for money.

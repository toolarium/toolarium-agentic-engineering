---
name: acme-pagination
description: List endpoints: paging parameters, the maximum page size and sorting. Use when an endpoint returns a list of records.
---

# Acme pagination

List endpoints take an `AcmePage` parameter (`@BeanParam AcmePage page`, from `com.acme.commons.rest`) and never return more than `AcmePage.MAX` (200) entries.

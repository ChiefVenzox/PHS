# PHS-T

The independent tokenizer, PHR1 actual serialized files and their eight synthetic corpus pairs remain unchanged in `../Fundamental_2026-12-01/`. Cold direct records cost 1.005–1.007× raw bytes; a reusable ABCD dictionary encoded BCDA holdout in 542 bytes, while unrelated repeated data and random bytes chose direct mode. Exact reconstruction and filesystem size were verified previously. This iteration did not substitute another tokenizer or compression algorithm.

PHFE sustained observations expose representation growth: baseline 12,860 bytes, then 1,655,211 bytes after 10,000 identical observations or 3,691,140 bytes after 10,000 new patterns. The current system retains all evidence and does not admit duplicate-aware observation storage. Any such admission rule must preserve the mathematical effect of repeated observations. Temporary logical prefix-state payload is reported separately from measured heap use.

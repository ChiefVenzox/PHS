# Root publication checksum correction

Before this publication, the clean public checkout at `72f40a4965c0a2f0450fdc6e129a0a3c83ffc86e7ba158679c65002a5d68e982` had 657 tracked files. The root `SHA256SUMS.txt` had 648 entries and excluded itself. Exactly eight tracked Phase 01 report files were absent, and the stored digests for `Research/V0.1/LATEST_RESULTS.md` and `Research/V0.1/RESULTS_INDEX.md` were stale. No extra untracked paths appeared in the manifest.

This publication preserves the historical Phase 01 phase-specific manifest. It recalculates the two index hashes and adds the eight Phase 01 files plus every new Phase 02 public artifact to the root manifest. The sole root-manifest exclusion is `SHA256SUMS.txt` itself, avoiding a circular digest. The Phase 02 manifest covers the Phase 02 report files and excludes itself. Both checksum correctness and tracked-file coverage are verified after staging, and the public `main` remote head is checked after push.

This correction changes publication inventory integrity; it does not alter Phase 01 historical measurements.

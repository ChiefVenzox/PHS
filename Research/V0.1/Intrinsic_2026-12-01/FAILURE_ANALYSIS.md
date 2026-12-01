# Failure and limitation analysis — 2026-12-01

- Original tokenizer admits all unseen pairs recursively, which can create many records; on its measured seeded ASCII fixture total PHS1 storage is 423,374 bytes for 32,768 raw bytes (12.920349x).
- The cost-gated recursive experiment substantially compresses repetitive fixtures but still expands seeded byte-random data to 261,642 bytes for 32,768 bytes (7.984680x). Its criterion uses observed frequency and a simplified exact record-cost model; it is not a global minimum.
- The internal evidence score is not external correctness: EXP032 gives a 100% train/validation route and 0% on a separate held-out label.
- Identical uncontextualized inputs with contradictory labels remain 50%; context dispatch requires an explicit context field.
- Recursive depth tests establish expression execution, not new computational capability. Results are only repeated concatenation.
- `evolve` is reproduction plus context dispatch and a preservation check; it is not a demonstrated general structural combination operator. Archived routes remain in memory.
- Temporal IDs currently serve addressing. No distinct computational benefit has been demonstrated.
- GPU gains apply to integer reductions only. Small workloads are substantially slower on GPU; no end-to-end path speedup or memory/energy claim is established.
- Whole-engine persistence, sustained growth, and independent integrated evaluation remain unimplemented or unrun.

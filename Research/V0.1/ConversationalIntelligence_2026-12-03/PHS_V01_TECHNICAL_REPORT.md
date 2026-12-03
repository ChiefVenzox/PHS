# PHS V0.1 native conversational experiment

CHAT-01–17: 14 PASS, 3 PARTIAL, 0 FAIL. The CLI processes actual text and learns explicit observations. Supported relationship questions return full text with provenance; unsupported questions abstain. Ordinary lookup/composition explains the finite successes. No neural learning or open-domain intelligence is established.

| Corpus rows | Sealed answers | Observations/s | Median complete response ms | Full snapshot bytes | Fact revisions | Structural generations |
|---:|---:|---:|---:|---:|---:|---:|
| 100 | 20/20 | 8617.284528 | 0.413167 | 43006 | 100 | 0 |
| 1000 | 200/200 | 1882.099411 | 4.318083 | 427852 | 1000 | 0 |

The corpus is deterministic and synthetic; sealed facts are explicitly taught before evaluation questions, and sealed labels never update the engine. Development results yield a global support-counted pre-execution estimate with unchanged ±8 points. `CHAT_BENCHMARKS.csv` includes UTF-8 bytes, logical IDs before learning, representation reuse measured after learning, tokenizer serialized bytes, dictionary growth, tokenization throughput, median text/grammar, relationship resolution, independent verification, prediction and fact admission time, output bytes/s, process peak RSS and full persistence. Reported medians are within-process stage samples, not isolated latency distributions. Temporary allocation high-water was NOT RUN; RSS is process peak. Time to first output equals one-shot complete response latency in this interface. No incremental token generation or token/s claim is made. GPU is unnecessary for this symbolic route. Original mathematical operators and Δ_PHS remain open.

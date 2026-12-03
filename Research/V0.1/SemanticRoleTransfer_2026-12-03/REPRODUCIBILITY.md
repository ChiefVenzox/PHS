# Reproducibility

The per-case and benchmark CSVs are synthetic measurements from a private local Swift package. This public checkout does not contain the role extension, original training corpus, experiment drivers or PHCL checkpoints, so independent public reproduction is currently unavailable. Source publication requires separate owner authorization.

The fresh 24-case seal was fixed before implementation and has SHA-256 d643e44da3c6857c1db7c7ef349bdc8117efe2e6bf3026c37dc5957ee0e06f29. All three conditions restored the same corrected checkpoint. Seven independent Release training processes per condition and seven repetitions of each of 24 inference cases per condition produced the published timing records. The ordinary control was implemented separately and had a source-level grammar prior; it is a functional comparison, not a matched primitive-operation efficiency experiment.

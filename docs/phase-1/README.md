# Phase 1 — Research & Feasibility deliverables

| Deliverable | What it contains |
| :--- | :--- |
| [PHASE_1_RESEARCH_REPORT.md](PHASE_1_RESEARCH_REPORT.md) | Master report: executive summary, Phase 0 baseline, feature→technology mapping, ranked candidates, licence & API feasibility summaries, POC summary, unsupported/restricted capabilities, recommended stack & module boundaries, risks, Phase 2 prerequisites, **PASS / FAIL gate** |
| [TECHNOLOGY_COMPARISON.md](TECHNOLOGY_COMPARISON.md) | Per-capability A/B/C strategy comparison with the mandated 7-criterion weighted scoring and raw candidate metadata (stars, licence, activity, SHA) |
| [LICENSE_AUDIT.md](LICENSE_AUDIT.md) | Licence verification for every candidate (GitHub/HF API + licence files read), redistribution obligations, compatibility with Iume's MIT distribution, per-candidate detail cards |
| [MACOS_API_FEASIBILITY.md](MACOS_API_FEASIBILITY.md) | Public-API feasibility with SDK-header citations: window intelligence, menu bar limits, PDF redaction, file safety, OCR/indexing, video, background removal, panels/glass, screenshots, trigger |
| [FEATURE_ENGINE_MAPPING.md](FEATURE_ENGINE_MAPPING.md) | Every MorphGlass feature → engine, Iume reuse, gap, work package; plus preservation map for existing Iume features |
| [POC_RESULTS.md](POC_RESULTS.md) | All 11 proof-of-concepts: setup, procedure, measured results, failure conditions, limitations, artifacts |
| [ARCHITECTURE_RECOMMENDATION.md](ARCHITECTURE_RECOMMENDATION.md) | Recommended `IumeCore/Morph/*` module boundaries, engine protocols, data models, flows, wiring points, availability strategy, security, testing, Phase 2 work-package order |
| [PHASE_1_DECISIONS.md](PHASE_1_DECISIONS.md) | Decision log (16 closed + 5 open owner decisions), deferred items, exact Phase 2 prerequisites |

Proof-of-concept code & evidence: [`experiments/phase1-poc`](../../experiments/phase1-poc/README.md) (isolated from `Sources/`; no production file modified).

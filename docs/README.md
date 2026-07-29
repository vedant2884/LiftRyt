# LiftRyt Documentation

Index of the full documentation set. Each row notes what exists today and
which phase fills in the rest.

| Document | Status | Lands in |
|---|---|---|
| [ARCHITECTURE.md](ARCHITECTURE.md) | Written for Phase 0, updated every phase | Ongoing |
| ER Diagram | Not started — no models exist yet | First phase that adds a database model (Phase 1, `User`) |
| API Documentation | FastAPI's auto-generated OpenAPI docs (`/docs`) cover this once routes exist | Phase 1+ |
| Folder Structure Guide | Covered inside ARCHITECTURE.md rather than a separate file | Phase 0 |
| Development Guide | Not started | Once local setup stabilizes past Phase 0 |
| Deployment Guide | Not started | When a real deployment target (not just local Docker) is chosen |
| UI Design System | Design tokens exist in code (`apps/mobile/lib/core/theme/`); a written design-system doc comes once more components exist to document | Mid-project |
| UX / HCI Decisions | Not started | As screens with real interaction decisions are built |
| Accessibility Checklist | Not started | Alongside the first real screens |
| Testing Strategy | Not started as a doc; the pattern (widget tests, repository unit tests with `mocktail`, backend tests with dependency-overridden `pytest`) is established in Phase 0 code | Written once more feature tests exist to generalize from |

Root [README.md](../README.md) has the project pitch and quickstart.

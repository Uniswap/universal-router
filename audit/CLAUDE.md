# Audit Reports

Security reports for the Universal Router and the v4 periphery code it depends on. The PDFs are the source of truth for findings; this file records what each one covers and the conventions for the folder.

## Reports

| File | Scope | Audited commits |
|---|---|---|
| `ABDK_Uniswap_UniversalRouter_v_2_0.pdf` | Universal Router 2.0 | |
| `DRAFT_ABDK_audit_periphery_universal_router.pdf` | v4 periphery as used by the router (draft, never finalized) | |
| `DRAFT_Spearbit_audit_UR.pdf` | Universal Router (draft, never finalized) | |
| `OpenZeppelin_audit_periphery_universal_router.pdf` | v4 periphery | |
| `Universal Router 2.1 And V4 Periphery Audit.pdf` | OpenZeppelin, Universal Router 2.1 and v4 periphery | |
| `Universal Router SwapProxy And Periphery Audit.pdf` | OpenZeppelin, `SwapProxy` (#469) and periphery | |
| `Universal Router 2.3.0 And V4 Periphery Diff Audit.pdf` | OpenZeppelin diff audit of 2.3.0 (#491, #497, #502, #504, #507, #508, #509; periphery #564, #584, #593), consolidated 2026-10-05 | router #512 at `8b8595ae`, periphery #593 at `0cc6e164` |
| `Sherlock_audit_UR_v2.3.0.pdf` | Sherlock Audit Engine contest on 2.3.0, window 2026-10-09 to 2026-10-21, fix review by pkqs90 signed off 2026-11-04 | router `26f89e6` (fixes final at `f9b7af8`), periphery `7ed84398` (fixes final at `1775b7a4`) |

## Conventions

- A report is committed with the PR that lands its fixes, or with the release prep when the fixes merged earlier. Do not commit a report before its findings are resolved or acknowledged.
- `DRAFT_` marks a report the firm never finalized. Cite it as a draft.
- The Sherlock report is an Audit Engine report: the severities and dispositions reflect Uniswap's triage of contest submissions, not Sherlock's own view. Finding numbers in commit messages and PR threads refer to its numbering.
- Both repos squash-merge and delete branches, so audited commits are kept reachable by tags (`2.3.0-audit-scope`, `2.3.0-audit-fixes` on the router; `ur-2.3.0-audit-scope`, `ur-2.3.0-audit-fixes` on v4-periphery). Tag any future audited commit the same way before its branch is deleted.
- Several filenames contain spaces (OpenZeppelin exports). Quote them in shell commands.
- Only report PDFs belong here. Keep notes, tooling and installers out of the folder.

## Auto-Update Instructions

After changes to files in this directory or subdirectories, run `/update-claude-md` to keep this documentation synchronized with the codebase.

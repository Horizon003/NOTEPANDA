# Collaboration book drafts • stages 7–11

This increment covers owner workflows only. Student libraries, public layouts, ordinary downloads and Workspace keep their existing storage and access paths. No API here publishes, transfers or opens academic files. A checked draft confirms metadata at the time of the request. It grants no entitlement and says nothing about the integrity of PDF bytes.

## Owner walkthrough

1. Open Admin → Collaborations or Import Center. The app generates an ID automatically. Advanced options exposes the ID and raw JSON for custom imports.
2. Choose From Google Drive, paste a chapter folder link and scan it. Select PDFs individually or use Select all. Enter the partner, year, subject and book title. For a single chapter, choose Enter manually instead. The editor uses natural filename order and numbers the selection from 1. Tap Review chapters. Tap a chapter to change the title or attach a PDF link. Add chapter appends the next number. Replacing a book requires confirmation.
3. Alternatively choose a blank or example chapter template. JSON uses a single collaboration with a books array. CSV and XLSX group rows into books. Keep the template header and one partner per file. Use years 1–5 and increasing chapter numbers. Replace example values and provide actual Drive references. Empty file IDs are draft warnings.
4. For Import with Prompt, review and redact authorized metadata. Only copy material approved for external use. Detection of sensitive text is incomplete. The app requests the schema from the Worker and copies a reviewed prompt to the clipboard on demand. It never submits it to an AI service. Copy the result and tap Paste a reply.
5. Review starts automatically. Switch preview years for multi-year books. Totals cover the whole draft. The book preview covers only the selected year. Save, reopen and check Drive metadata. Resolve warnings before checking. Changing content or restoring an earlier version requires fresh verification.
6. Duplicate creates an unsaved configuration with shared references. A new ID is generated automatically. Archive retains version history. Restore appends a draft. On conflict, preserve unsaved edits locally in a secure location before reopening.

## Worker contract and limits

POST /v1/admin/collaborations requires a Firebase bearer token matching ADMIN_UID. Each handler response carries a requestId. The server uses the same closed schema for validation and prompt generation. Unknown properties including policy overrides fail. Requests are limited to 128 KiB, 20 books and 100 chapters across one document.

| operation | additional fields | result |
|---|---|---|
| schema | none | current import schema |
| list | optional offset | up to 20 latest heads and more flag |
| read | id | document, metadata and latest 30 history entries |
| preview | document, year | counts, pending issues and filtered books without source IDs |
| scan | folder | accessible PDF metadata and warnings |
| draft | id, base, document | new revision or unchanged current document |
| verify | id, base | checked revision and Drive metadata |
| archive | id, base | archived revision |
| restore | id, base, source | draft copied from source revision |

Use base 0 for creation. Writes compare the current revision inside the insert. A stale base returns 409. Re-read after uncertain network outcomes. Validation failures return 422, oversized bodies 413, missing items 404, Drive throttling 429 and unavailable configuration 503.

## Staging and rollback

Use the existing Worker and D1 binding. Back up the target first. Apply only the additive collaboration_revisions table and index from push-worker/schema.sql before enabling the Worker route. No existing records need conversion. Restrict database access because manifests include private file IDs and the audit actor. Set DRIVE_CLIENT_EMAIL, DRIVE_PRIVATE_KEY and DRIVE_ROOT_ID on the Worker via secret management. Grant the service account read access only to the selected library and enable Drive API. Keep credentials out of Flutter, logs and manifests. Use the existing trusted PUSH_API_BASE build configuration. Validate owner and student access separately before rollout. Deployment requires owner approval.

Scan accepts the configured root or one direct child, up to 100 entries and ten pages. It skips shortcuts and non-PDF items. Verification accepts up to 30 PDFs in six folders. Larger drafts cannot be checked in one operation. The OAuth scope permits metadata only. Local verification uses simulated Drive responses. Roll back the client and Worker together while retaining the additive table and all historical revisions.

## Outstanding work

- [x] Owner drafts, revisions, archive, restore, duplicate, year preview and chapter table round trip
- [x] Bounded Drive folder scan, selected metadata, schema-based prompt and local Worker bridge tests
- [ ] Live Drive validation, background recursive jobs, sync, artwork cache and complete template catalog
- [ ] Partner branding, fine-grained roles, book extraction, protected vault, reader, Workspace enforcement and student publication
- [ ] Device validation, accessibility matrix and production migration rehearsal

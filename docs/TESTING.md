# Release checklist

Automated tests exercise generated records at 100, 10,000 and 50,000 items, image hashing, source rules, SQLite persistence, protected photos, changed assets and swipe UI. These are synthetic tests.

Before promoting a preview to stable, record device model, OS, dataset size and results for each item on Android and iPhone using disposable, backed-up photos.

- Test denial, limited access, expansion, revocation, cloud-only originals and empty libraries.
- Compare camera, WhatsApp, Telegram, Instagram, screenshots, scans and renamed imports. Check that manual labels survive restarts.
- Test photo grids at all three dataset sizes. Measure peak memory, time to first thumbnails and scroll performance. Pause scanning at low battery and resume.
- Test offline and inspect outbound traffic. Test biometric success, cancellation, backgrounding and restart.
- Check all four directions, short gestures, zoom, undo, skip, heart, long-press selection, sharing, rotation, dark mode and screen readers.
- Use identical files, edits and bursts to verify suggested keepers. Ensure no automatic trash requests.
- Cancel both confirmation steps, modify or favorite candidates externally, remove some from another app and check partial failures. Verify trash and restore on each platform. Check cloud synchronization with disposable data.
- Verify release signatures and checksums. Smoke test updates over the previous APK and confirm local state persists.

# GitHub Repository Setup Cheatsheet

Use these copy-paste-ready snippets when creating the GitHub repo.

---

## Repository Description (About → Description, 350 chars max)

Pick whichever fits your voice — all three are well under the limit.

### Option A — Concise & punchy (recommended, 105 chars)
> A privacy-first iOS teleprompter. Type, import .docx, OCR photos, or scan paper. 100% on-device, zero deps.

### Option B — Feature-led (148 chars)
> Lightweight SwiftUI teleprompter for iOS 17+. Manual input, TXT/DOCX import, photo OCR, multi-page document scanning. All on-device with Apple Vision.

### Option C — For vloggers (186 chars)
> Vlog teleprompter for iPhone. Adjustable speed & font, mirror mode, landscape lock, dark mode. Import scripts from text files, Word docs, photos, or scan paper directly with the camera.

---

## Repository Topics (About → Topics)

Paste these one by one (GitHub allows up to 20 topics):

```
ios
iphone
swift
swiftui
teleprompter
vlog
ocr
vision-framework
visionkit
prompter
content-creation
video-production
docx-parser
on-device
privacy-first
```

---

## Website URL (About → Website)

Leave blank for now, or use:
```
https://github.com/<your-username>/VlogPrompter
```

---

## Suggested Repo Name
```
VlogPrompter
```
or alternatives:
- `vlog-prompter-ios`
- `iOS-Teleprompter`
- `swift-teleprompter`

---

## First Commit & Push

Run from the project root:

```bash
cd /Users/carery/WorkBuddy/2026-05-26-10-20-27/VlogPrompter

# Initialize repo
git init -b main
git add .
git commit -m "Initial commit: VlogPrompter v1.0"

# Add your remote (replace <your-username>)
git remote add origin git@github.com:<your-username>/VlogPrompter.git
# or HTTPS:
# git remote add origin https://github.com/<your-username>/VlogPrompter.git

# Push
git push -u origin main
```

---

## Suggested Release Tag (after first push)

Cut a v1.0 release on GitHub:

- **Tag**: `v1.0.0`
- **Release title**: `v1.0.0 — First public release`
- **Description**:

```markdown
## ✨ Initial Release

A lightweight, privacy-first iOS teleprompter built with SwiftUI.

### Features
- 📝 Manual script input + TXT / RTF / DOCX file import
- 🖼️ Photo OCR via Apple Vision
- 📷 Camera capture OCR
- 📑 Multi-page document scanner with auto perspective correction
- 🎬 Full-screen prompter with adjustable speed, font size, dark mode, mirror mode, landscape lock
- 🔒 100% on-device — no network, no analytics

### Requirements
- iOS 17+
- Xcode 15+
- Free Apple ID for sideloading

See README for installation instructions.
```

---

## Optional: Pre-push Sanity Check

```bash
# Make sure no DerivedData / build artifacts get committed
git status --ignored

# Verify .app bundle and DerivedData are excluded
git ls-files | grep -E "\.app$|DerivedData|\.dd"   # should print nothing
```

---

## Troubleshooting

**`git push` says "Updates were rejected because the remote contains work that you do not have locally"**
→ The repo on GitHub already has a README/LICENSE auto-generated. Either:
- Recreate the repo without README/LICENSE, or
- `git pull --rebase origin main` then `git push -u origin main`

**Want to add screenshots to README**
→ Drop them in `docs/screenshots/` and replace the `_coming soon_` placeholders in `README.md`.

# Tasks

## 1. Repository & Roadmap Setup

- [ ] 1.1 Create `README.md` summarizing project goals, target Arch Linux profile, and the separate-machine QEMU test loop workflow, and verify links and markdown structure
- [ ] 1.2 Create `ROADMAP.md` derived from `archforge-project-plan.md` reflecting the scoped-in vs. deferred items from `proposal.md`, and verify phase alignment

## 2. Minimal Reference Inventory

- [ ] 2.1 Capture the curated list of default official Japanese fonts and opt-in AUR Japanese fonts from the current host into `docs/system-inventory/japanese-fonts.md` and verify package names with `pacman`
- [ ] 2.2 Record baseline system reference values (user/group/shell, locale, keymap, kernel, and firewall defaults) into `docs/system-inventory/base-profile.md` and verify consistency against `specs/`

## 3. OpenSpec Foundation Verification

- [ ] 3.1 Run `openspec validate "define-archforge-foundation" --strict` and confirm the change passes with zero errors or warnings

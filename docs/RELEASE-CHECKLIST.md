# DuelBook release checklist

Use this before handing a build to players.

- [ ] `/duelbook selftest` prints `Selftest: N passed, 0 failed` in the real client.
- [ ] One real duel on two accounts is recorded on both clients.
- [ ] After logout and login, the persistence marker and that duel are still there.
- [ ] `luac5.1`, the offline tests, and `luacheck` pass.
- [ ] `ns.VERSION`, `ns.ADDON_VERSION`, and `## Version` in `DuelBook.toc` match.
- [ ] New or changed sound files were checked after a full client restart, not only `/reload`.

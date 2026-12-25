# Fix log

## 2026-12-24 The build could install an app with a broken signature

Symptom: `./build.sh` said "installed … (signed: …)", but the app's signature didn't verify.
Cause: the script took the first certificate listed, which can be listed and still not sign, and hid codesign's failure with `|| true`.
Fix: `build.sh` tries each certificate on a small file and uses the first that signs, stops when compiling, signing or verifying fails, and replaces the installed app only after that.
Rule: Never hide a signing failure. Verify the finished app before it replaces the one that works.

## 2026-12-10 A mod that fails to copy loses the one that was there

Symptom: adding a mod again (same name, a newer version) that failed to copy, for example a file in it that couldn't be read, left half of the new mod in `game/mods/<category>/` and none of the old one.
Cause: `ModFiles.add` removed the old mod first and then copied the new one into its place, so a copy that failed after the removal left nothing whole behind.
Fix: `ModFiles.add` copies beside the old mod (a dot name the Mods list skips) and swaps it in with `FileManager.replaceItemAt`, keeping the old one aside until the swap is done. Checked in "Adding a mod again that fails to copy keeps the mod that was there".
Rule: replace a file or folder that holds people's data by building the new one beside it and swapping it in one step (`replaceItemAt`), never by removing the old one first.

# Bitsfall scripts

Audit scripts from the Bitsfall YouTube channel: real enterprise misconfigs, rebuilt and fixed.

- YouTube: https://www.youtube.com/@Bitsfall
- Site: https://bitsfall.com

Each folder belongs to one episode.

| Episode | Misconfig | Script |
| --- | --- | --- |
| 1 | GPO linked, wallpaper never shows (User settings on a computer-only OU, no loopback) | [ep01-gpo-wallpaper-loopback](ep01-gpo-wallpaper-loopback/) |
| 2 | Cleanup script deleted every domain user (local-user script run on a DC) | [ep02-ad-delete-protection](ep02-ad-delete-protection/) |

## Before you run anything

- Read the script first. They are short on purpose.
- Test in a lab before you run them in production.
- The audit scripts only read. If a script changes something, its README says so at the top.

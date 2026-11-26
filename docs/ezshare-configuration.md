# ez Share card configuration

Recorded 2026-09-21 on a 32 GB ez Share Wi-Fi SD card used with an AirSense 11.

## Use a regular browser, not the macOS Wi-Fi sign-in window

After joining the card's Wi-Fi, open **http://192.168.4.1/photo** in a regular
browser and select **Change Configuration**. Avoid configuring it through the
fixed macOS “Join ez Share” sign-in window.

In this session, pressing Confirm in that sign-in window appeared to do nothing,
and the default administrator password continued to work after reloading. The
user identified the regular browser page as the required route. The sign-in
window appears to mishandle the page's confirmation flow; its precise internal
failure was not captured. Successful persistence of a new password still needs
verification.

The card's own JavaScript shows the expected save sequence:

1. Enter the changed settings and click **Confirm**.
2. Accept the second dialog, **“Wish to modify?”**.
3. Wait for the approximately 15-second configuration countdown.
4. Reconnect if necessary and verify login using the new credentials.

The page reports success after a timer, so the message alone is not proof that
the new credentials persisted. Some unsuccessful HTTP requests produce no error
message. Do not assume a silent click saved the settings.

The card also redirects some pages to `ezshare.card`, which failed DNS resolution
in the Studio's browser during this session. The direct IP URL above worked;
no global DNS or host networking changes were needed.

## Password limits verified from this card's form and JavaScript

| Setting | Length | Allowed characters |
| --- | --- | --- |
| Administrator password | 1–8 characters | ASCII letters, digits, underscore, space |
| Wi-Fi password | 8–63 characters | ASCII letters, digits, underscore; no spaces |
| Wi-Fi network name (SSID) | 1–32 characters | ASCII letters, digits, underscore, space |

The administrator input has `maxlength="8"`, so longer input can be silently
truncated. Common password punctuation such as `!`, `@`, `#`, and `-` is rejected.
The Wi-Fi validator also permits an empty password; do not select that option.
These findings apply to the inspected firmware, not necessarily every ez Share
model. Sources on the card: `/config`, `/i-share/res/config.js`, and
`/i-share/res/help.js`. Never put chosen passwords in project documentation.

Change and verify the administrator password first, then change the Wi-Fi
password and reconnect. The user enters and submits new credentials directly.

## Credential recovery already verified

The [manufacturer's reset procedure](https://fccid.io/A7JEZS128/User-Manual/Users-Manual-1903595.pdf)
is to insert the card in a computer, remove only the root `ezshare.cfg` file,
and safely eject it. This resets the SSID and credentials; formatting is not
required. Back up the card before doing this. The zero-byte `ezshare.cfg` is a
reset marker, not a text file for editing passwords.

The reset was verified after a complete backup of the card's non-macOS files.
Only `ezshare.cfg` was removed. The remaining files were checked against the
backup before ejecting the card, and the default administrator login worked
after reinsertion.

Factory defaults: SSID `ez Share`, Wi-Fi password `88888888`, administrator
password `admin`. The backup contains real device/health data and stays outside Git.

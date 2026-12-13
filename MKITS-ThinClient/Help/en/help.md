# MKITS-ThinClient

## Description

This software can turn a standard Windows PC into a dedicated ThinClient so it only establishes a defined Remote Desktop connection. This way, older/slower or generally outdated Windows versions can still be used effectively.

## Features

- RDP connection with options
- Auto-connect and auto-shutdown timers
- Language selection and basic settings
- Installation tools (name/workgroup, power options, updates, autologon, autostart)
- Override: launch desktop (Explorer)
- Optional debug logging

## Operation

- **Connect:** select or enter the server address, then click **Connect** or press Enter.
- **Automatic connection:** while a countdown runs on the button, the program connects by itself when it ends. If the server cannot be reached yet (e.g. right after switching on), it tries again after a few seconds.
- **Esc** cancels a running countdown (connect or shutdown).
- **After the session:** the PC shuts down after a short countdown; **Cancel** prevents this. If the session ends right away (e.g. wrong password), the PC stays on.
- **Shut down** and **Restart:** with the buttons at the bottom, each with a confirmation.
- **F1** or **?** opens this help. **About & license** (bottom left) shows the version, license and contact.

## Legal

This software is provided "as is", without warranties or guarantees of any kind. The author is not liable for failures, data loss, downtime, or any direct/indirect damages arising from use, misuse, or inability to use the application. Use at your own risk.

## License

MKITS-ThinClient is source-available and offered under two licenses:

- **PolyForm Noncommercial License 1.0.0:** free of charge for any noncommercial use – for individuals, schools, universities and other educational institutions, charitable organizations and non-profits, research organizations and government institutions. For these purposes the program may also be modified and shared.
- **Commercial license:** for companies, self-employed people and any other commercial use, including internal use. Request by e-mail (see Contact).

**About & license** at the bottom left of this window shows the full license text.

## Contact

- MK-ITSolutions
- <hello@mk-itsolutions.tech>
- <https://mk-itsolutions.tech>
- Source code: <https://github.com/MK-ITS/MKITS-ThinClient>

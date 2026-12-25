# Security

- Root on the phone is used by scripts in this repo only: `j2me-set.sh`, `j2me-saves.sh`, and those of qin-f22pro-toolkit named in `config/toolkit.pin`. They listen on no port and send nothing anywhere.
- The installer downloads two apps and six files, over HTTPS, and refuses any whose SHA-256 is not the one recorded here. It turns off neither Google Play Protect nor Magisk's questions.
- Root for Termux is root for everything you run in Termux.

Found a problem? Open an issue, or contact the maintainer listed on the GitHub profile; do not post device identifiers.

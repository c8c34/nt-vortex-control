# NT Vortex Control

A lightweight, dependency-free PowerShell wrapper around the official Nexus Mods Vortex command-line interface. Query mod lists and profiles as structured objects without clicking through the mod manager.

**Status:** Initial release, tested on Windows with Vortex 2.12.0 and PowerShell 7. This is an independent utility, not an official Nexus Mods product.

## Requirements

- Windows and PowerShell 7+
- Vortex installed in its standard location: `C:\Program Files\Black Tree Gaming Ltd\Vortex\Vortex.exe`
- Vortex 2.12.0 (other versions have not been tested)

Download `Vortex-Control.ps1` and run it from PowerShell. Vortex may need to be closed normally for its native read-only state queries to work.

## Examples

```powershell
.\Vortex-Control.ps1 Status
.\Vortex-Control.ps1 Profiles | Format-Table
.\Vortex-Control.ps1 Mods -Game x4foundations | ConvertTo-Json -Depth 6
# Specify the target profile if a game has multiple profiles:
.\Vortex-Control.ps1 Mods -Game x4foundations -Profile YOUR_PROFILE_ID
```

The default game is `x4foundations`; use the Vortex game ID for another game. `Mods` returns installed mod identifiers, names, versions and states, and enabled flags where a matching profile is available.

## Native action requests

```powershell
.\Vortex-Control.ps1 ActivateGame -Game x4foundations
.\Vortex-Control.ps1 ActivateProfile -Profile YOUR_PROFILE_ID
.\Vortex-Control.ps1 InstallArchive -Game x4foundations -Path "C:\Downloads\trusted-mod.zip"
# Download or install an authorized NXM/HTTPS download URL:
.\Vortex-Control.ps1 Download -Game x4foundations -Url 'YOUR_DOWNLOAD_URL'
.\Vortex-Control.ps1 InstallUrl -Game x4foundations -Url 'YOUR_DOWNLOAD_URL'
```

These commands hand the request to Vortex. A submitted request is **not** proof that installation/download or profile activation completed. Vortex may need its own UI, account authorization, installer selections, or deployment steps. Verify the result in Vortex. Select the intended game before installing. The wrapper refuses installation and download when the current game differs from the requested game.

Only use archives and download links you trust and are authorized to use. This tool never changes Vortex's core program or edits its database directly. It does not bypass Nexus Mods authentication, paid membership features, downloads restrictions or approval steps. No network server, API key storage, or background polling is added.

## Verified behavior and limitations

- Verified local status, profile and mod-list queries against Vortex 2.12.0.
- Verified wrong-game guard before any download or installation starts.
- Confirmed native command-line support for archive/URL install, downloads and game/profile selection; actual mod-changing operations have not yet been end-to-end tested by this project.
- Enabling/disabling individual mods, conflict resolution and deploying mods are not implemented.
- If state keys or native CLI behavior change, the wrapper may require updates.

See [the Vortex command-line reference](https://github.com/Nexus-Mods/Vortex/wiki/MODDINGWIKI-Users-Troubleshooting-Command-Line-Parameters).

## 中文说明

本工具通过 Vortex 自带命令读取游戏配置档、MOD 清单、版本和启用状态，不模拟鼠标，不修改程序核心，也不直接修改数据库。下载安装、切换游戏等命令由 Vortex 本身处理，执行结果需另外核验。适合脚本和个人 AI 助手使用。

## License

MIT. See [LICENSE](LICENSE). Vortex is a separate application; no Vortex source code or proprietary game files are included.

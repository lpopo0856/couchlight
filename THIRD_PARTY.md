# Third-party references

The ZIP contains the Couchlight source, tests and documentation. The MSI also contains PowerShell 7 and the compiled `Couchlight.exe` launcher. External programs and drivers are not bundled: they are installed by you, or downloaded from their official releases by **Required programs…** when you ask, and retain their own licenses. Couchlight's GPL-3.0-or-later license covers Couchlight only; it does not change the licenses of those programs.

- [Sunshine](https://github.com/SunshineStream/Sunshine) supplies display management and streaming. See its [configuration](https://docs.lizardbyte.dev/projects/sunshine/master/md_docs_2configuration.html).
- [Moonlight Qt](https://github.com/moonlight-stream/moonlight-qt) is a compatible client.
- [Virtual Display Driver](https://github.com/VirtualDrivers/Virtual-Display-Driver) (MIT) is one possible monitor provider; Couchlight can install its signed driver package on request.
- [ViGEmBus](https://github.com/nefarius/ViGEmBus) (BSD-3-Clause) provides the virtual controller Sunshine uses; Couchlight can install its official installer on request.
- Sunshine (GPL-3.0) can likewise be installed on request from its official Windows installer.
- [Steam](https://store.steampowered.com/) and Steam Streaming Speakers are Valve products.
- [PowerShell](https://github.com/PowerShell/PowerShell) supplies the scripting host. The MSI bundles the official PowerShell 7 ZIP for Windows x64 unchanged (MIT License, © Microsoft Corporation); its `LICENSE.txt` and `ThirdPartyNotices.txt` are installed with it in `pwsh\`.
- The MSI is built with the [WiX Toolset](https://github.com/wixtoolset/wix) (MS-RL). Its standard setup dialogs are part of the installer; the artwork is Couchlight's own (`installer/make-art.ps1`).
- [Microsoft WebView2 SDK](https://www.nuget.org/packages/Microsoft.Web.WebView2) (BSD-style license, © Microsoft) is downloaded from nuget.org on first use of the built-in admin window, not bundled. It uses the Microsoft Edge WebView2 Runtime that ships with Windows 11.
- Windows display integration uses Windows system APIs through Couchlight's own native interop code.

Names and trademarks belong to their respective owners. This community project has no affiliation with those projects or vendors.

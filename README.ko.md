# Couchlight

[English](README.md) · [繁體中文](README.zh-TW.md) · [简体中文](README.zh-CN.md) · [日本語](README.ja.md) · [설정 상세(영어)](docs/SETUP.md) · [테스트 목록(영어)](docs/TESTING.md) · [GPL-3.0 라이선스](LICENSE)

**PC는 평소처럼 쓰면서 Steam 게임은 TV에서.** 이 Windows 도구는 Sunshine, Moonlight, 가상 디스플레이와 함께 Steam Big Picture와 게임을 TV로 보내고, 바탕 화면은 원래 모니터에 그대로 둡니다. 스트리밍 중에는 Sunshine이 PC 소리를 TV로 보냅니다.

현재 **v0.8.0 미리 보기**입니다. Windows 11 x64, Steam, Sunshine이 필요하며 PowerShell 7은 포함되어 있습니다. Raspberry Pi는 Moonlight 클라이언트의 한 예일 뿐입니다.

## 시작하기

1. [최신 릴리스](https://github.com/lpopo0856/couchlight/releases)에서 **`.msi`**를 내려받아 엽니다. 내 Windows 계정에만 설치되며(관리자 권한 불필요) PowerShell 7이 포함되어 있습니다. 설치 파일에 아직 코드 서명이 없어 "Windows의 PC 보호"가 표시될 수 있습니다. **추가 정보** → **실행**을 누르세요.
2. **Launch Couchlight**를 선택한 채로 **Finish**를 누릅니다. 다음부터는 시작 메뉴, 바탕 화면 바로 가기 또는 시계 옆 아이콘으로 열 수 있습니다.
3. Couchlight가 함께 쓰는 무료 프로그램 세 개를 확인합니다: [Sunshine](https://github.com/SunshineStream/Sunshine)(스트리밍 서버), [Virtual Display Driver](https://github.com/VirtualDrivers/Virtual-Display-Driver)(게임용 가상 모니터), [ViGEmBus](https://github.com/nefarius/ViGEmBus)(가상 컨트롤러). 없는 프로그램은 **필수 프로그램** 창에 무엇을 내려받는지 정확히 표시됩니다. 버전이 고정된 GitHub 공식 릴리스이며 SHA-256과 게시자 서명을 확인합니다. **내려받아 설치**를 누르고 관리자 승인을 한 번 하면 됩니다. 이미 설치된 프로그램은 그대로 둡니다. Couchlight가 설치한 Sunshine에는 Couchlight가 관리하는 관리자 비밀번호가 설정되므로 Sunshine 웹 페이지가 필요 없습니다. 다시 시작하라는 안내가 나오면 Windows를 다시 시작하세요.
4. **설정…**을 누르고 자동으로 선택된 가상 디스플레이와 해상도를 확인한 뒤 **저장**을 누릅니다. Sunshine에 설정을 적용할지(원래 설정을 먼저 백업, 관리자 권한 필요), 로그인 시 자동으로 시작할지 묻습니다.
5. Couchlight 이전부터 Sunshine을 써 왔다면: **계정…**을 누르고 **현재 비밀번호 사용**(Sunshine 사용자 이름과 비밀번호 입력) 또는 **새 무작위 비밀번호로 재설정**을 고릅니다.
6. 페어링: TV의 Moonlight에서 이 PC를 고르면 Couchlight의 PIN 창이 자동으로 열립니다. PIN을 입력하고 **페어링**을 누릅니다.
7. 업데이트는 새 MSI를 그대로 설치하면 되고, 제거는 **설정 → 앱**에서 합니다. 세 프로그램 중 Couchlight가 설치한 것이 있으면 제거할 때 함께 제거할지 묻습니다. 직접 설치한 프로그램은 제거하지 않으며 묻지도 않습니다. 설정은 `%LOCALAPPDATA%\Couchlight`에 남습니다.

Moonlight로 연결하고 Steam Big Picture를 엽니다. 제어판에는 현재 상태와 문제가 알기 쉽게 표시되며, 문제가 생기면 **복구** 버튼을 쓸 수 있습니다.

## 제어판

| 영역 | 표시 | 버튼 |
|---|---|---|
| Couchlight | 감시, Windows 시작 시 실행, 스트리밍, 가상 디스플레이, 문제 | 시작 / 중지, 자동 실행, 설정…, 복구 |
| Sunshine | Sunshine, Windows 시작 시 실행, 설정 적용 여부, TV 오디오, 관리 계정, 페어링된 기기 | 시작 / 중지, 자동 실행, 기기 페어링…, 계정…, 관리 페이지 열기 |

Couchlight가 실행 중이면 시계 옆 알림 영역에 아이콘이 표시됩니다. 두 번 클릭하면 제어판이 열리고, 오른쪽 클릭으로 페어링, Sunshine 관리 페이지, 언어 변경, 중지를 할 수 있습니다.

**페어링:** Moonlight에서 이 PC를 선택하면 Couchlight의 PIN 창이 자동으로 열립니다. Moonlight에 표시된 PIN을 입력하고 [페어링]을 누르면 끝이며, Sunshine 웹 페이지를 열 필요가 없습니다. 창에는 요청이 어디서 왔는지(로컬 네트워크, VPN, 인터넷)와 남은 유효 시간이 표시됩니다. 모르는 기기라면 [거부]를 누르세요. 페어링된 목록에서 [일시 중지]를 누르면 페어링을 해제하지 않고 그 기기의 연결을 막을 수 있습니다. Sunshine 관리 비밀번호는 Couchlight가 관리합니다(사용자 이름 `couchlight`, 무작위 생성, 내 Windows 계정으로만 해독 가능하게 저장). [계정…]에서 보기와 복사가 가능하므로 언제든 직접 로그인할 수 있습니다.

**언어:** English, 繁體中文, 简体中文, 日本語, 한국어. 기본적으로 Windows 표시 언어를 따르며, 제어판 오른쪽 위의 지구본 버튼(또는 알림 영역 아이콘 메뉴의 지구본 항목)으로 바꿀 수 있습니다.

## 하는 일

- Sunshine의 디스플레이 목록을 읽어 가상 디스플레이와 그에 맞는 Sunshine 설정을 제안합니다.
- Sunshine의 확장 디스플레이 모드를 사용하므로 실제 모니터는 켜진 채로 쓸 수 있습니다.
- 모든 Steam 라이브러리를 찾아 Big Picture와 게임 창을 가상 디스플레이로 옮깁니다. Wallpaper Engine, SteamVR 등은 기본으로 제외되며 직접 추가할 수도 있습니다.
- 게임 실행 시 앞으로 가져와 컨트롤러가 동작하게 할 수 있습니다(선택).
- Sunshine의 `audio_sink`를 선택한 가상 스피커로 설정해, 스트리밍 중에는 PC의 모든 소리를 TV로 보내고 끝나면 되돌립니다.
- 스트리밍 도중 Sunshine이 멈추면 15초 뒤 저장해 둔 모니터 배치로 되돌립니다.
- 설정, 복구 데이터, Sunshine 원래 설정은 `%LOCALAPPDATA%\Couchlight`에 보관합니다.

Sunshine을 대체하거나 별도의 Windows 세션을 만들지 않으며, Sunshine·가상 디스플레이 드라이버·ViGEmBus는 **내려받아 설치**를 눌렀을 때만 설치합니다. Sunshine과는 이 PC 안에서만 통신합니다(`https://localhost:47990`). 내려받는 것은 모두 동의한 경우에만이며, 이 프로그램들의 GitHub 공식 릴리스와 내장 관리 페이지에 쓰는 nuget.org의 Microsoft WebView2 SDK뿐입니다.

## 명령줄

화면에서 할 수 있는 일은 PowerShell 7에서도 할 수 있습니다:

```powershell
pwsh -NoProfile -File .\Couchlight.ps1 inspect      # 디스플레이, 오디오 기기, Steam 목록
pwsh -NoProfile -File .\Couchlight.ps1 setup -Width 2560 -Height 1440 -Hz 60 -Focus
pwsh -NoProfile -File .\Couchlight.ps1 apply        # Sunshine에 적용(먼저 백업)
pwsh -NoProfile -File .\Couchlight.ps1 start        # 감시를 백그라운드에서 시작
pwsh -NoProfile -File .\Couchlight.ps1 install      # 로그인 시 자동 시작
pwsh -NoProfile -File .\Couchlight.ps1 status
pwsh -NoProfile -File .\Couchlight.ps1 components          # Sunshine / VDD / ViGEmBus 설치 여부
pwsh -NoProfile -File .\Couchlight.ps1 components-install  # 없는 프로그램을 내려받아 확인 후 설치
```

설치된 버전은 `%LOCALAPPDATA%\Programs\Couchlight`에 있으며 자체 PowerShell이 들어 있습니다. 그 폴더에서 `.\pwsh\pwsh.exe -NoProfile -File .\Couchlight.ps1 <명령>`을 실행하세요. 릴리스 페이지의 ZIP은 폴더에서 바로 실행하려는 사람을 위한 것입니다. 압축을 풀고 `Couchlight.cmd`를 두 번 클릭하세요(PowerShell 7.4 이상 필요). Windows가 "디지털 서명되지 않음"으로 거부하면 그 폴더에서 `Get-ChildItem -Recurse | Unblock-File`을 한 번 실행하세요. 모든 명령은 [설정 상세](docs/SETUP.md)에 있습니다.

## 제한 사항

- 같은 Sunshine 호스트의 모든 Moonlight 클라이언트가 이 설정을 공유합니다. Sunshine 로그로는 클라이언트를 구분할 수 없습니다.
- TV와 PC는 Windows 전경 포커스를 공유합니다. 바탕 화면 창을 클릭하면 게임이 일시 정지될 수 있습니다. 테두리 없는 창 모드를 권장하며, 일부 전용 전체 화면 게임은 배치를 따르지 않습니다.
- 스트리밍 중에는 PC의 모든 소리가 TV로 가고, 연결을 끊기 전까지 PC 스피커는 소리가 나지 않습니다. 앱별 오디오 분배는 0.3.0에서 제거했습니다.
- Raspberry Pi 5 + Windows 11 환경에서 개발했습니다. 다른 하드웨어는 [테스트 보고](docs/TESTING.md)가 필요합니다.

## 프로젝트

[기여 안내](CONTRIBUTING.md) · [보안](SECURITY.md) · [서드파티](THIRD_PARTY.md) · [변경 기록](CHANGELOG.md)(영어)

독립 커뮤니티 프로젝트이며 각 공급업체와 관련이 없습니다.

이 프로젝트는 0.7.0부터 [GNU 일반 공중 사용 허가서 버전 3 또는 이후 버전(GPL-3.0-or-later)](LICENSE)을 따릅니다. 자유롭게 사용, 수정, 배포할 수 있지만 수정본을 배포할 때는 같은 라이선스로 소스 코드를 공개해야 합니다. 이 소프트웨어는 어떠한 보증도 하지 않습니다. 0.6.1까지의 버전은 MIT 라이선스로 배포되었습니다. 드라이버, Steam, Sunshine, Moonlight는 각자의 라이선스를 따릅니다.

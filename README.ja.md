# Couchlight

[English](README.md) · [繁體中文](README.zh-TW.md) · [简体中文](README.zh-CN.md) · [한국어](README.ko.md) · [セットアップの詳細（英語）](docs/SETUP.md) · [テスト項目（英語）](docs/TESTING.md) · [GPL-3.0 ライセンス](LICENSE)

**PC はいつも通り使いながら、Steam のゲームはテレビで。** この Windows ツールは Sunshine、Moonlight、仮想ディスプレイと組み合わせて、Steam Big Picture とゲームをテレビに送り、デスクトップは手元のモニターに残します。ストリーミング中は Sunshine が PC の音声をテレビに送ります。

現在 **v0.8.0 プレビュー版** です。Windows 11 x64、Steam、Sunshine が必要です。PowerShell 7 は同梱されています。Raspberry Pi は Moonlight クライアントの一例です。

## はじめに

1. [最新リリース](https://github.com/lpopo0856/couchlight/releases)から **`.msi`** をダウンロードして開きます。あなたの Windows アカウントにだけインストールされ（管理者権限は不要）、PowerShell 7 も含まれています。インストーラーはまだコード署名されていないため、「Windows によって PC が保護されました」と表示されることがあります。**詳細情報** → **実行** を押してください。
2. **Launch Couchlight** にチェックを入れたまま **Finish** を押します。次回からはスタート メニュー、デスクトップのショートカット、または時計の横のアイコンから開けます。
3. Couchlight は一緒に使う 3 つの無料プログラムを確認します：[Sunshine](https://github.com/SunshineStream/Sunshine)（ストリーミング サーバー）、[Virtual Display Driver](https://github.com/VirtualDrivers/Virtual-Display-Driver)（ゲーム用の仮想モニター）、[ViGEmBus](https://github.com/nefarius/ViGEmBus)（仮想コントローラー）。足りないものは **必要なプログラム** ウィンドウに、何をダウンロードするかがはっきり表示されます。バージョン固定の GitHub 公式リリースで、SHA-256 と発行元の署名を確認します。**ダウンロードしてインストール** を押し、管理者の承認を 1 回行うだけです。インストール済みのものはそのままです。Couchlight がインストールした Sunshine には Couchlight が管理する管理者パスワードが設定されるので、Sunshine の Web ページは不要です。再起動を求められたら Windows を再起動してください。
4. **設定…** を押し、自動で選ばれた仮想ディスプレイと解像度を確認して **保存** を押します。Sunshine への書き込み（元の設定を先にバックアップ、管理者権限が必要）とサインイン時の自動起動を確認されます。
5. Couchlight より前から Sunshine を使っていた場合：**アカウント…** を押し、**現在のパスワードを使う**（Sunshine のユーザー名とパスワードを入力）か **新しいランダムなパスワードにリセット** を選びます。
6. ペアリング：テレビの Moonlight でこの PC を選ぶと、Couchlight の PIN ウィンドウが自動で開きます。PIN を入力して **ペアリング** を押します。
7. 更新するときは新しい MSI をそのままインストールし、削除は **設定 → アプリ** から行います。3 つのプログラムのうち Couchlight がインストールしたものがあれば、アンインストール時に一緒に削除するか確認されます。ご自分でインストールしたプログラムは削除されず、確認もされません。設定は `%LOCALAPPDATA%\Couchlight` に残ります。

Moonlight で接続して Steam Big Picture を開きます。コントロール パネルには現在の状態と問題がわかりやすく表示され、うまくいかないときは **復旧** ボタンを使えます。

## コントロール パネル

| 欄 | 表示 | ボタン |
|---|---|---|
| Couchlight | 監視、Windows 起動時に開始、ストリーミング、仮想ディスプレイ、問題 | 開始 / 停止、自動起動、設定…、復旧 |
| Sunshine | Sunshine、Windows 起動時に開始、設定の適用状態、テレビの音声、管理アカウント、ペアリング済みデバイス | 開始 / 停止、自動起動、デバイスのペアリング…、アカウント…、管理ページを開く |

Couchlight の実行中は、時計の横の通知領域にアイコンが表示されます。ダブルクリックでコントロール パネル、右クリックでペアリング、Sunshine 管理ページ、言語の切り替え、停止ができます。

**ペアリング：** Moonlight でこの PC を選ぶと、Couchlight の PIN ウィンドウが自動で開きます。Moonlight に表示された PIN を入力して「ペアリング」を押すだけで、Sunshine の Web ページを開く必要はありません。ウィンドウには要求の送信元（ローカルネットワーク、VPN、インターネット）と残りの有効時間が表示されます。心当たりのないデバイスは「拒否」を押してください。ペアリング済みの一覧で「一時停止」を押すと、ペアリングを解除せずにそのデバイスの接続を止められます。Sunshine の管理パスワードは Couchlight が管理します（ユーザー名 `couchlight`、ランダムに生成し、あなたの Windows アカウントでのみ復号できる形で保存）。「アカウント…」で表示・コピーできるので、いつでも自分でサインインできます。

**言語：** English、繁體中文、简体中文、日本語、한국어。既定では Windows の表示言語に従います。コントロール パネル右上の地球ボタン（または通知領域アイコンのメニューにある地球の項目）で変更できます。

## できること

- Sunshine のディスプレイ一覧を読み取り、仮想ディスプレイとそれに合った Sunshine の設定を提案します。
- Sunshine の拡張ディスプレイ モードを使うので、実際のモニターはオンのまま使えます。
- すべての Steam ライブラリを検出し、Big Picture とゲームのウィンドウを仮想ディスプレイに移動します。Wallpaper Engine や SteamVR などは既定で除外され、自分で追加することもできます。
- ゲーム起動時に前面に表示し、コントローラーが効くようにできます（任意）。
- Sunshine の `audio_sink` を選んだ仮想スピーカーに設定し、ストリーミング中は PC の音声をすべてテレビに送り、終了後に戻します。
- ストリーミング中に Sunshine が止まった場合、15 秒後に保存しておいたモニター配置に戻します。
- 設定、復旧用データ、Sunshine の元の設定は `%LOCALAPPDATA%\Couchlight` に保存します。

Sunshine の置き換えや別の Windows セッションの作成は行いません。Sunshine、仮想ディスプレイ ドライバー、ViGEmBus をインストールするのは **ダウンロードしてインストール** を押したときだけです。Sunshine とはこの PC 上だけで通信します（`https://localhost:47990`）。ダウンロードはすべて同意したときだけで、これらのプログラムの GitHub 公式リリースと、内蔵の管理ページに使う nuget.org の Microsoft WebView2 SDK だけです。

## コマンド ライン

画面でできることは PowerShell 7 からも実行できます：

```powershell
pwsh -NoProfile -File .\Couchlight.ps1 inspect      # ディスプレイ、音声デバイス、Steam の一覧
pwsh -NoProfile -File .\Couchlight.ps1 setup -Width 2560 -Height 1440 -Hz 60 -Focus
pwsh -NoProfile -File .\Couchlight.ps1 apply        # Sunshine に書き込み（先にバックアップ）
pwsh -NoProfile -File .\Couchlight.ps1 start        # 監視をバックグラウンドで開始
pwsh -NoProfile -File .\Couchlight.ps1 install      # サインイン時に自動起動
pwsh -NoProfile -File .\Couchlight.ps1 status
pwsh -NoProfile -File .\Couchlight.ps1 components          # Sunshine / VDD / ViGEmBus のインストール状況
pwsh -NoProfile -File .\Couchlight.ps1 components-install  # 足りないものをダウンロード・確認してインストール
```

インストール版は `%LOCALAPPDATA%\Programs\Couchlight` にあり、専用の PowerShell が入っています。そのフォルダーで `.\pwsh\pwsh.exe -NoProfile -File .\Couchlight.ps1 <コマンド>` を実行します。リリース ページの ZIP はフォルダーから直接実行したい人向けです。展開して `Couchlight.cmd` をダブルクリックします（PowerShell 7.4 以降が必要）。「デジタル署名されていない」として Windows に拒否された場合は、そのフォルダーで一度 `Get-ChildItem -Recurse | Unblock-File` を実行してください。すべてのコマンドは[セットアップの詳細](docs/SETUP.md)にあります。

## 制限事項

- 同じ Sunshine ホストのすべての Moonlight クライアントがこの設定を共有します。Sunshine のログではクライアントを区別できません。
- テレビと PC は Windows の前面フォーカスを共有します。デスクトップのウィンドウをクリックするとゲームが一時停止することがあります。ボーダーレス ウィンドウ モードがおすすめです。一部の排他フルスクリーンのゲームは配置に従いません。
- ストリーミング中は PC の音声がすべてテレビに送られ、切断するまで PC のスピーカーは鳴りません。アプリごとの音声の振り分けは 0.3.0 で廃止しました。
- Raspberry Pi 5 + Windows 11 の環境で開発しています。ほかのハードウェアについては[テスト報告](docs/TESTING.md)をお待ちしています。

## プロジェクト

[貢献ガイド](CONTRIBUTING.md) · [セキュリティ](SECURITY.md) · [サードパーティ](THIRD_PARTY.md) · [変更履歴](CHANGELOG.md)（英語）

独立したコミュニティ プロジェクトで、各ベンダーとは関係ありません。

このプロジェクトは 0.7.0 から [GNU 一般公衆利用許諾書 第 3 版またはそれ以降（GPL-3.0-or-later）](LICENSE)で提供しています。自由に使用・改変・再配布できますが、改変版を配布するときは同じライセンスでソースコードを公開する必要があります。本ソフトウェアは無保証です。0.6.1 までのバージョンは MIT ライセンスで公開されました。ドライバー、Steam、Sunshine、Moonlight はそれぞれのライセンスに従います。

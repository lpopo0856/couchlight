# Couchlight

[English](README.md) · [繁體中文](README.zh-TW.md) · [简体中文](README.zh-CN.md) · [한국어](README.ko.md) · [セットアップの詳細（英語）](docs/SETUP.md) · [テスト項目（英語）](docs/TESTING.md) · [MIT ライセンス](LICENSE)

**PC はいつも通り使いながら、Steam のゲームはテレビで。** この Windows ツールは Sunshine、Moonlight、仮想ディスプレイと組み合わせて、Steam Big Picture とゲームをテレビに送り、デスクトップは手元のモニターに残します。ストリーミング中は Sunshine が PC の音声をテレビに送ります。

現在 **v0.6.0 プレビュー版** です。Windows 11 x64、Steam、Sunshine、PowerShell 7.4 以降（無料。なければインストールを案内します）が必要です。Raspberry Pi は Moonlight クライアントの一例です。

## はじめに

1. [Sunshine](https://github.com/SunshineStream/Sunshine) をインストールし、[Moonlight](https://moonlight-stream.org/) で普通にストリーミングできることを確認します。
2. EDID 対応の仮想モニターを **1 つだけ** インストールします（例：署名済みの [Virtual Display Driver](https://github.com/VirtualDrivers/Virtual-Display-Driver)）。その後 Sunshine を再起動します。
3. このプロジェクトをダウンロードし、残しておくフォルダー（例：`ドキュメント\Couchlight`）に展開します。
4. **`Couchlight.cmd`** をダブルクリックします。PowerShell 7 がなければ winget でのインストールを提案します。
5. **設定…** を押し、自動で選ばれた仮想ディスプレイと解像度を確認して **保存** を押します。Sunshine への書き込み（元の設定を先にバックアップ、管理者権限が必要）とサインイン時の自動起動を確認されます。
6. **デスクトップにショートカット** を押すと、次回からデスクトップでコントロール パネルを開けます。

Moonlight で接続して Steam Big Picture を開きます。コントロール パネルには現在の状態と問題がわかりやすく表示され、うまくいかないときは **復旧** ボタンを使えます。

## コントロール パネル

| 欄 | 表示 | ボタン |
|---|---|---|
| Couchlight | 監視、Windows 起動時に開始、ストリーミング、仮想ディスプレイ、問題 | 開始 / 停止、自動起動、設定…、復旧 |
| Sunshine | Sunshine、Windows 起動時に開始、設定の適用状態、テレビの音声、管理アカウント、ペアリング済みデバイス | 開始 / 停止、自動起動、デバイスのペアリング…、アカウント…、管理ページを開く |

Couchlight の実行中は、時計の横の通知領域にアイコンが表示されます。ダブルクリックでコントロール パネル、右クリックでペアリング、Sunshine 管理ページ、言語の切り替え、停止ができます。

**ペアリング：** Moonlight でこの PC を選ぶと、Couchlight の PIN ウィンドウが自動で開きます。Moonlight に表示された PIN を入力して「ペアリング」を押すだけで、Sunshine の Web ページを開く必要はありません。Sunshine の管理パスワードは Couchlight が管理します（ユーザー名 `couchlight`、ランダムに生成し、あなたの Windows アカウントでのみ復号できる形で保存）。「アカウント…」で表示・コピーできるので、いつでも自分でサインインできます。

**言語：** English、繁體中文、简体中文、日本語、한국어。既定では Windows の表示言語に従います。コントロール パネル右上の地球ボタン（または通知領域アイコンのメニューにある地球の項目）で変更できます。

## できること

- Sunshine のディスプレイ一覧を読み取り、仮想ディスプレイとそれに合った Sunshine の設定を提案します。
- Sunshine の拡張ディスプレイ モードを使うので、実際のモニターはオンのまま使えます。
- すべての Steam ライブラリを検出し、Big Picture とゲームのウィンドウを仮想ディスプレイに移動します。Wallpaper Engine や SteamVR などは既定で除外され、自分で追加することもできます。
- ゲーム起動時に前面に表示し、コントローラーが効くようにできます（任意）。
- Sunshine の `audio_sink` を選んだ仮想スピーカーに設定し、ストリーミング中は PC の音声をすべてテレビに送り、終了後に戻します。
- ストリーミング中に Sunshine が止まった場合、15 秒後に保存しておいたモニター配置に戻します。
- 設定、復旧用データ、Sunshine の元の設定は `%LOCALAPPDATA%\Couchlight` に保存します。

ドライバーのインストール、Sunshine の置き換え、別の Windows セッションの作成は行いません。Sunshine とはこの PC 上だけで通信します（`https://localhost:47990`）。ダウンロードするのは、内蔵の管理ページに使う Microsoft WebView2 SDK だけで、同意したときに nuget.org から 1 回だけ取得します。

## コマンド ライン

画面でできることは PowerShell 7 からも実行できます：

```powershell
pwsh -NoProfile -File .\Couchlight.ps1 inspect      # ディスプレイ、音声デバイス、Steam の一覧
pwsh -NoProfile -File .\Couchlight.ps1 setup -Width 2560 -Height 1440 -Hz 60 -Focus
pwsh -NoProfile -File .\Couchlight.ps1 apply        # Sunshine に書き込み（先にバックアップ）
pwsh -NoProfile -File .\Couchlight.ps1 start        # 監視をバックグラウンドで開始
pwsh -NoProfile -File .\Couchlight.ps1 install      # サインイン時に自動起動
pwsh -NoProfile -File .\Couchlight.ps1 status
```

ZIP をダウンロードしてスクリプトを直接実行すると、「デジタル署名されていない」として Windows に拒否されることがあります。プロジェクト フォルダーで一度 `Get-ChildItem -Recurse | Unblock-File` を実行するか、これに対応済みの `.cmd` ランチャーを使ってください。すべてのコマンドは[セットアップの詳細](docs/SETUP.md)にあります。

## 制限事項

- 同じ Sunshine ホストのすべての Moonlight クライアントがこの設定を共有します。Sunshine のログではクライアントを区別できません。
- テレビと PC は Windows の前面フォーカスを共有します。デスクトップのウィンドウをクリックするとゲームが一時停止することがあります。ボーダーレス ウィンドウ モードがおすすめです。一部の排他フルスクリーンのゲームは配置に従いません。
- ストリーミング中は PC の音声がすべてテレビに送られ、切断するまで PC のスピーカーは鳴りません。アプリごとの音声の振り分けは 0.3.0 で廃止しました。
- Raspberry Pi 5 + Windows 11 の環境で開発しています。ほかのハードウェアについては[テスト報告](docs/TESTING.md)をお待ちしています。

このプロジェクトは [MIT ライセンス](LICENSE)です。ドライバー、Steam、Sunshine、Moonlight はそれぞれのライセンスに従います。

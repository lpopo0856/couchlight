# GitHub repository settings

Suggested slug: `couchlight`

**About**

Windows companion for Sunshine and Moonlight. Move Steam Big Picture and games to a virtual display, split audio, and play on TV with PC monitors off.

**Topics** (paste individually into GitHub's About settings)

```text
sunshine moonlight moonlight-qt game-streaming steam steam-big-picture virtual-display virtual-display-driver headless-gaming couch-gaming windows-11 powershell csharp audio-routing multi-monitor raspberry-pi remote-play htpc
```

## Releasing

Releases are built by GitHub Actions (`.github/workflows/release.yml`), never by hand:

1. Set `$BridgeVersion` in `src/Common.ps1` and add a `## <version>` section to `CHANGELOG.md`. Commit and push to `main`.
2. Tag and push: `git tag v0.2.2-preview` then `git push origin v0.2.2-preview`.
3. The workflow runs the tests, checks the tag matches the version, builds `Couchlight-v<version>.zip` from the tagged commit with `git archive`, writes `SHA256SUMS.txt`, and creates the release with the changelog section as notes. Tags containing `-` (for example `-preview`) are marked Pre-release.

## 發佈前檢查

1. 只上傳 Couchlight 目錄內的檔案，包含 .github、.gitignore 和 LICENSE。請勿上傳上一層的 PC 備份、舊版工具或 SSH 檔案。
2. 建立空白 GitHub repo。專案已有 README、MIT LICENSE 及 .gitignore，不必重複建立。預設分支建議使用 main。
3. 發佈前檢查 git status 和 git diff --cached。確認沒有私人資料，使用公開或 GitHub noreply 信箱提交。
4. 在 About 填入上方描述與 Topics。這些值不會因上傳 README 而自動套用。
5. 啟用 Issues、Actions、Private vulnerability reporting。建議主分支要求 Windows checks 通過。依專案需求決定是否要求審核。
6. Release 由推送 tag 觸發 GitHub Actions 自動建立（見上方 Releasing），不要手動打包上傳。請勿將實機未驗證的組合標成正式支援。

## 建議關鍵字

Sunshine Moonlight 串流、Steam 大螢幕模式、Windows 虛擬顯示器、關螢幕玩遊戲、樹莓派客廳遊戲主機、音訊分流、手把操作、多螢幕串流、headless Steam streaming、Moonlight audio routing、Windows virtual monitor。

[GitHub topics guide](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/classifying-your-repository-with-topics)

# Nordic nRF52840 Dongle（PCA10059）で HID Remapper を使う

このフォークの Bluetooth 版は、Nordic 純正の nRF52840 Dongle（基板番号 PCA10059）で Bluetooth LE HID 機器の入力を USB HID として出力します。出荷時の MBR と Nordic Open USB DFU ブートローダーを使うため、UF2 ファイルはありません。Web 設定の **Flash firmware** は UF2 ブートローダー向けです。この基板の更新には側面の RESET ボタンと Nordic DFU を使います。

## ファームウェアのダウンロード

[フォークの Actions](https://github.com/madebyinlet/hid-remapper/actions/workflows/build-nrf.yml) で対象のコミットまたはブランチの成功した **build-nrf** 実行を開き、**Artifacts** の **artifact-nrf52840dongle** をダウンロードして展開します。中にある `remapper_nrf52840dongle.zip` が DFU パッケージで、`remapper_nrf52840dongle.hex` が Programmer 用のアプリイメージです。

GitHub CLI で取得するには、フォークの `master` で成功した実行を一覧表示し、目的の実行 ID を `RUN_ID` に指定します。

```sh
gh run list -R madebyinlet/hid-remapper -w build-nrf.yml -b master -s success
RUN_ID='一覧で選んだ実行 ID'
gh run download "$RUN_ID" -R madebyinlet/hid-remapper -n artifact-nrf52840dongle
```

## Apple Silicon MacBook Air から書き込む

USB-C–USB-A データ対応アダプターなどでドングルを接続し、基板側面の横向きの **RESET** ボタンを押します。赤色 LED がゆっくり明滅すれば DFU モードです。

### nRF Util で ZIP を書き込む

Nordic の macOS 用ユニバーサルバイナリをインストールします。 [nRF Util の公式インストール手順](https://docs.nordicsemi.com/r/bundle/nrfutil/page/guides/installing.html/installing-nrf-util-from-the-web-default)

```sh
mkdir -p "$HOME/.local/bin"
curl -fL https://files.nordicsemi.com/artifactory/swtools/external/nrfutil/executables/universal-apple-darwin/nrfutil \
  -o "$HOME/.local/bin/nrfutil"
chmod +x "$HOME/.local/bin/nrfutil"
export PATH="$HOME/.local/bin:$PATH"
```

新しく開くターミナルでも使うには、上の `export PATH` の行を `~/.zshrc` に追加します。`~/.local/bin/nrfutil` を直接実行することもできます。

DFU モードで `ls /dev/cu.usbmodem*` を実行すると、RESET 後に現れたシリアルポートを確認できます。展開したファイルのあるディレクトリに移動してから、次のいずれかの方法で書き込みます。

Apple Silicon では Nordic の現行 `nrfutil device` を推奨します。一覧に表示された DFU デバイスのシリアル番号を指定します。USB DFU には J-Link が不要なので、`JLinkARM DLL not found` の警告が出ても、ドングルが一覧に表示されていれば続行できます。 [インストールの前提条件](https://docs.nordicsemi.com/r/bundle/nrfutil/page/guides/installing.html/prerequisites) [Nordic Secure DFU の手順](https://docs.nordicsemi.com/r/bundle/nrfutil/page/nrfutil-device/nrfutil-device-program.html/programming-over-nordic-secure-dfu)

```sh
nrfutil install device
nrfutil device list --traits nordicDfu
nrfutil device program --firmware remapper_nrf52840dongle.zip --serial-number '実機のシリアル番号'
```

USB シリアルポートを直接指定する方法もあります。Apple Silicon では `nrf5sdk-tools` 1.1.0 の内部実行ファイルに Rosetta が必要です。未導入なら以下の最初のコマンドで導入し、ポート名を実機のものに置き換えて書き込みます。 [Zephyr の純正ブートローダー手順](https://docs.zephyrproject.org/latest/boards/nordic/nrf52840dongle/doc/index.html#option-1-using-the-built-in-bootloader-only)

```sh
softwareupdate --install-rosetta
nrfutil install nrf5sdk-tools=1.1.0
nrfutil nrf5sdk-tools dfu usb-serial \
  --package remapper_nrf52840dongle.zip \
  --port /dev/cu.usbmodem123456781 --baud-rate 115200
```

### Programmer で HEX を書き込む

[nRF Connect for Desktop](https://www.nordicsemi.com/Products/Development-tools/nRF-Connect-for-Desktop) で **Programmer** をインストールして起動します。DFU モードのドングルを **Select device** で選び、`remapper_nrf52840dongle.hex` を **File Memory Layout** に追加して **Write** を押します。 [Nordic の Programmer 手順](https://docs.nordicsemi.com/r/bundle/nrf-connect-for-desktop/page/app/pc-nrfconnect-programmer/programming_nrf52840_dongle.html)

## ペアリングと LED

Chrome または Edge で [Web 設定](https://remapper.org/config/) を開いて HID Remapper に接続します。入力機器をペアリングモードにし、Web 設定で **Pair new device** を押すか、ドングル上面のユーザーボタン **SW1** を短く押します。登録済みの機器がない場合は起動時にペアリングモードに入ります。

- **緑（LD1）** は入力を受信すると短く点灯します。
- **青（RGB LED）** はペアリング中に点灯し続けます。通常は現在の接続台数だけ周期的に点滅し、接続がなければ消灯します。
- **赤（RGB LED）** がゆっくり明滅している間は純正ブートローダーの DFU モードです。

ペアリング情報をすべて削除するには **Forget all devices** をクリックするか、SW1 を 3 秒以上長押しします。

中古のドングルなどで別のファームウェアのデータが `0xDC000` から始まる領域に残っていると、NVS のマウントに失敗して設定やペアリング情報を保存できないことがあります。Web 設定で保存した後、USB を抜き差しして設定と自動再接続を確認してください。

## 復旧と純正ブートローダーの保護

アプリが起動しなくなったら側面の RESET ボタンを押し、赤 LED の明滅と macOS の `/dev/cu.usbmodem*` または Programmer のデバイス一覧で DFU を確認してから、正常なファームウェアを書き直します。MBR や純正ブートローダーを消去した場合は SWD デバッガが必要です。 [Nordic の「Revert to production bootloader」手順](https://devzone.nordicsemi.com/guides/short-range-guides/b/getting-started/posts/nrf52840-dongle-programming-tutorial#revert-to-production-bootloader)

純正ブートローダーを維持するため、以下の操作は行わないでください。

- `nrf52840dongle/nrf52840/bare` 向けビルドや UF2、Adafruit ブートローダーの書き込み
- `nrfjprog --eraseall`、`nrfutil device erase`、`nrfutil device recover`
- SWD デバッガを接続しての `west flash`

## 上流との同期

`origin` がフォークを指していることを確認します。`upstream` が未登録の場合は最初のコマンドで追加し、フォークの `master` に上流の変更を取り込みます。

```sh
git remote add upstream https://github.com/jfedor2/hid-remapper.git
git switch master
git fetch upstream && git merge upstream/master
git push origin master
```

`firmware/**` のみの変更は Bluetooth ビルドのパスフィルターに含まれません。同期後に自動実行されなかった場合や、フォークでの成果物の保存期限（90 日）が過ぎた場合は、手動で再ビルドします。

```sh
gh workflow run build-nrf.yml -R madebyinlet/hid-remapper --ref master
```

競合しやすい箇所は `firmware-bluetooth/build.sh` のターゲット一覧と `.github/workflows/build-nrf.yml` の成果物処理です。SDK の更新時は CI ログでアプリの開始アドレス `0x1000`、終了アドレス `0xDC000` 未満、NVS 領域 `0xDC000–0xDFFFF` を確認します。実機では書き込みとペアリングに加え、USB を抜き差しした後の設定とボンドの保持を確認してください。

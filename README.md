# Withist (ｳｨｼｽﾄ)

やりたいことと、大切なことのリスト。iOS 26以降。

## iPhoneに入れる

1. [Actions](https://github.com/ffuime/withist/actions/workflows/build.yml) の最新の成功した実行から `Withist-ipa` をダウンロードし、展開して `Withist.ipa` を取り出す
2. Sideloadly や AltStore などで、自分のApple IDで署名して入れる(無料のApple IDでは7日ごとに入れ直す)

入れ直すときは、アプリを消さずに上書きする。消すとデータも消えるので、先に「設定 > バックアップ > 書き出す」を使う。

## 共有

「設定 > グループ」でグループを作り、QRコード・リンク・招待コードのどれかで招待する。ログインは要らない。

- グループの全員が、どの項目も編集・達成・削除できる。「自分だけ」にした項目は送られない
- 変更は、アプリを開いているあいだに数秒おきに届く。閉じているあいだの通知はない(Apple Developer Programが必要なため)
- 2人が同じ項目の別々の欄を変えたら両方残る。同じ欄なら、あとから届いたほうになる
- データは `withist.ffui.me` のCloudflare Worker (`server/`) とD1に置く。通信は暗号化されるが、保存の中身は暗号化していない
- 最後の1人が抜けると、サーバーのデータは消える

## 場所の写真

場所の検索と写真にはGoogle Places API (New) を使う。APIキーはアプリの「設定 > Google APIキー」で入れ、端末のキーチェーンだけに保存する。**このリポジトリは公開なので、キーをコミットしない。**

## 開発

- `Withist/` に置いたファイルは自動でプロジェクトに入る
- アイコンは [Qicons](https://ffui.me/qicons/)。使うものを `tools/export-qicons.mjs` の一覧に足し、`node tools/export-qicons.mjs` で書き出す(選ぶ画面の一覧 `IconCatalog.swift` も同時にできる)
- アプリアイコンの元は `tools/app-icon/`
- pushすると、GitHub Actionsが署名なしのIPAを作り、シミュレータで操作を通して画面を撮る
- 共有のサーバーは `server/`。手元では `npx wrangler d1 migrations apply withist --local` のあと `npx wrangler dev`、確認は `node test.mjs`、公開は `npx wrangler deploy`
- 「カテゴリ」は、コードの中では `Genre` という名前(保存済みのデータを引き継ぐため)
- 起動引数 `-demo` で、見本データ入りの画面になる(Debugビルドのみ)

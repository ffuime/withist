# Withist (ｳｨｼｽﾄ)

やりたいことと、大切なことのリスト。iOS 26以降。

## iPhoneに入れる

1. [Actions](https://github.com/ffuime/withist/actions/workflows/build.yml) の最新の成功した実行から `Withist-ipa` をダウンロードし、展開して `Withist.ipa` を取り出す
2. Sideloadly や AltStore などで、自分のApple IDで署名して入れる(無料のApple IDでは7日ごとに入れ直す)

入れ直すときは、アプリを消さずに上書きする。消すとデータも消えるので、先に「設定 > バックアップ > 書き出す」を使う。

## 場所の写真

場所の検索と写真にはGoogle Places API (New) を使う。APIキーはアプリの「設定 > Google APIキー」で入れ、端末のキーチェーンだけに保存する。**このリポジトリは公開なので、キーをコミットしない。**

## 開発

- `Withist/` に置いたファイルは自動でプロジェクトに入る
- アイコンは [Qicons](https://ffui.me/qicons/)。使うものを `tools/export-qicons.mjs` の一覧に足し、`node tools/export-qicons.mjs` で書き出す(選ぶ画面の一覧 `IconCatalog.swift` も同時にできる)
- アプリアイコンの元は `tools/app-icon/`
- pushすると、GitHub Actionsが署名なしのIPAを作り、シミュレータで操作を通して画面を撮る
- 「カテゴリ」は、コードの中では `Genre` という名前(保存済みのデータを引き継ぐため)
- 起動引数 `-demo` で、見本データ入りの画面になる(Debugビルドのみ)

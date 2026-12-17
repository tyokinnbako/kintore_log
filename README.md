# kintore_log

筋トレ記録から、部位ごとのセット数バランスと回復日数を計算するコマンドです。
`--graph` オプションを付けると、6部位のバランスと回復状態をまとめたレーダーチャート画像を出力できます。

## 動作環境

- Ubuntu 24.04
- Python 3.12
- matplotlib 3.6.3（`--graph` オプションを使う場合のみ）

## インストール

```
$ git clone [https://github.com/tyokinnbako/kintore_log.git](https://github.com/tyokinnbako/kintore_log.git)
$ cd kintore_log
```

通常のテキスト出力はそのまま `./kintore_log` で実行できます。
グラフ出力機能（`--graph`）を使う場合は、`matplotlib` をインストールしてください。

```
$ sudo apt update
$ sudo apt install -y python3-matplotlib
```

## 使い方

標準入力から筋トレ記録を渡します。

```
$ cat examples/workouts.txt | ./kintore_log
```

レーダーチャートを画像として保存する場合は、`--graph` に出力ファイル名を指定します。対応形式は `png`、`jpg`、`pdf`、`svg` です（拡張子を付けない場合は `png` 形式で保存されます）。

```
$ ./kintore_log --graph balance.png < examples/workouts.txt
```

使い方を表示する場合は `--help` を指定します。

```
$ ./kintore_log --help
```

## 入力

1行が1回のトレーニングで、日付、種目名、部位、セット数を半角スペースで区切って書きます。空行は無視されます。

```
2026-11-20 bench_press chest 3
```

- 日付: トレーニングした日（`YYYY-MM-DD` 形式、月と日は2桁で0埋め）
- 種目名: メモ用の文字列（スペースは含められません。集計には使いません）
- 部位: `chest`、`back`、`shoulders`、`arms`、`legs`、`abs` のいずれか
- セット数: 1以上の半角整数

## 出力

通常実行では、他のコマンドに渡しやすいテキスト形式で標準出力に出します。

```
balance
chest 7.0 53.8
back 3.0 23.1
shoulders 0.0 0.0
arms 0.0 0.0
legs 3.0 23.1
abs 0.0 0.0
low shoulders
recovery
chest 0 REST
back 2 OK
shoulders - NONE
arms - NONE
legs 1 REST
abs - NONE
```

- `balance`: 部位ごとの合計セット数と割合（%）です。`low` はセット数が最も少ない部位です（同率の場合は `chest`、`back`、`shoulders`、`arms`、`legs`、`abs` の順で先頭の部位を出します）。
- `recovery`: 入力の中で最も新しい日を基準に、各部位を最後に鍛えてからの経過日数と状態を出します。2日以上たっていれば `OK`、2日未満なら `REST`、記録がない部位は `NONE` です。
- `--graph`: 6部位の割合をレーダーチャートで描き、各部位の点の色で回復状態（緑: `OK`、赤: `REST`、灰: `NONE`）を表示します。

サンプルデータ（`examples/workouts.txt`）から出力したレーダーチャートの例です。

![レーダーチャートの出力例](examples/balance.png)

入力形式に誤りがある場合、記録が1件もない場合、オプションや保存先が不正な場合は、標準エラー出力にメッセージを出して終了コード `2` で終わります。

## テスト

グラフ出力のテストには `matplotlib` が必要です。`matplotlib` がない環境では、グラフ出力のテストだけ `SKIP` と表示して省略されます。

```
$ bash test.bash
```

すべてのテストに通ると `OK` と表示されます。

## ライセンス

- MIT License
- © 2026 Akira Niitsuma

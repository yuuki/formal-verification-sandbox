# はじめてのモデル検査 ── vmtier の5つの小さな実験

**「同時に1件だけ」と決めたのに、なぜ2件目が始まるのか？** この問いを、S3 に接続せずに調べます。紙とターミナルを用意してください。

[yuuki/vmtier の specs/](https://github.com/yuuki/vmtier/tree/94667bcebbcced8ea692caede2ce7bc069d16ae7/specs) を題材に、各ファイルから安全性のルールを1つずつ選んで書き直した入門用モデルです。壊した版は学習用です。実装に同じバグがあるという意味ではありません。

## 1. まず失敗させる（5分）

この作業環境では準備済みです。新しい環境では Node.js 20 以上で `npm ci` を実行します。以下はリポジトリ直下で実行してください。

```sh
./lab
```

赤い `[violation]` と終了コード1が出れば、最初の実験は成功です。**反例**とは、ルールを破る具体的な手順です。出力の各行はその瞬間のシステムの写真だと思ってください。

| 状態 | 直前の出来事 | busy（ヘッダ待ち） | bodies（開いた本文の数） | 通信中の合計 |
|---|---|---|---|---|
| 0 | 初期状態 | false | 0 | 0 |
| 1 | A を開始 | true | 0 | 1 |
| 2 | A のヘッダを受信 | false | 1 | 1 |
| 3 | B を開始 | true | 1 | **2** |

HTTP ではヘッダが届いたあとも本文を読み続けます。状態2で次の要求を受け付けてよいでしょうか？ 紙に状態2を書き、次に「本文を閉じる」「B を開始する」の2本の矢印を描いてください。前者だけを試すテストではこのバグを見逃します。

## 2. Quint を読んで直す（10分）

[models/s3budget.qnt](models/s3budget.qnt) を開きます。Quint はシステムの状態、許す操作、守りたい条件を書く言語です。通信先やバイト列など、今回の判断に関係しない情報を省いたものが**モデル**です。

- `var` が状態を記憶し、`init` が最初の値を決めます。
- `action` が1手の変化（遷移）を表します。`busy` は現在、`busy'` は次の値です。`bodies' = bodies` は値を維持します。
- `all { ... }` の条件は同時に成立します。上から順に実行する代入文ではありません。`not(busy)` は開始できる条件（ガード）です。
- `any { ... }` では実行可能な候補のどれか1つを選びます。1手の途中に別の操作は割り込めません。どこで手を分けるかも設計の一部です。
- `Safety` は初期状態を含むどの到達可能な状態でも真であってほしい条件（**不変条件**）です。ここではヘッダ待ちを1件、開いている本文を各1件と数えます。

**やってみる**　`broken` の中の `start,` を1行だけ変え、状態2から B を開始できないようにしてください。`Safety` はそのままにします。再度 `./lab` を実行し、状態3がどう変わるか確認します。

<details>
<summary>解答と、修正が強すぎないかの確認</summary>

`all { bodies == 0, start },` と書きます。状態3で本文を閉じ、状態4で次の通信が始まります。`start` を常に禁止しても上限は守れますが、通信できなくなります。成功例も読みましょう。

`./lab run s3budget step` で用意済みの修正版を実行できます。次の実験用に `broken` の行を元の `start,` に戻してください。

</details>

## 3. 同じルールを3通りで調べる（10分）

`./lab 検査方法 モデル名 操作名 手数` の順です。操作名は `broken` が故障版、`step` が修正版です。[lab](lab) を開くと実際の Quint コマンドを読めます。

| 実行するコマンド | 予想と照合する結果 |
|---|---|
| `./lab run s3budget broken 5` | Quint が実行例を選んで試し、3手の反例を表示 |
| `./lab apalache s3budget broken 2` | 2手以内には反例なし |
| `./lab apalache s3budget broken 3` | 3手で違反 |
| `./lab tlc s3budget broken` | 上限違反を発見 |
| `./lab tlc s3budget step` | 3つの異なる状態を探索し尽くして違反なし |

- **Quint run** はランダムに実行を試します。ここでは再現用の種を42に固定し、最大100回試します。違反が見つからなくても、未実行の順序が残る可能性があります。
- **Apalache** は「初期状態から指定手数以内に違反する操作列が存在するか」を論理式に変換します。整数や真偽値の制約を解く SMT ソルバーを使います。2手の緑と3手の赤は両立します。初期状態は0手目です。
- **TLC** は Quint から変換した TLA+ を使い、到達できる状態をたどります。既に調べた状態に戻れば、その先を繰り返し調べる必要はありません。ここでは手数の指定は使いません。修正版で状態2から0へ矢印を引き、なぜ無限に通信できるのに3状態で済むか考えてください。

全探索が完了しても、結論はこのモデルとこの条件の範囲です。たとえば「いつか必ず本文が閉じる」という進行の保証や、Go 実装がモデル通りに動くことは別の問いです。故障版では本文数が際限なく増え得ますが、今回は途中で違反が見つかります。

新しい環境での検査には Java 17 以上も必要です。初回は Quint が Apalache 0.62.4 などを `.tools/` に取得するためネット接続が必要です。検査用サーバーがポート8822を使うため、1コマンドずつ実行します。`[violation]` のない起動エラーや型エラーは反例に数えません。

## 4. 残り4題を自分で検査する（各5分）

まず表の問いに答え、次に下のコマンドで確かめます。各ファイルの末尾にある `broken` と `step` の引数がどう違うか探してください。

| 教材 | 実行前の問い | 原典で探す性質 |
|---|---|---|
| [sharedread](models/sharedread.qnt) | 2人で同じデータを読んでいる。1人が離れたら共有処理を止めてよい？ | LiveWaitersNotCanceled |
| [admission](models/admission.qnt) | 2ブロックのうち1つだけ送って期限切れ。成功と返せる？ | NoTruncatedSuccess |
| [coldread](models/coldread.qnt) | キャッシュにデータがある。カタログ停止中でも成功と返せる？ | SuccessPlannedFromCatalog |
| [lifecycle](models/lifecycle.qnt) | 回収担当が削除対象を確保した。まだ実体があれば公開してよい？ | PublishedObjectsDurable |
| [s3budget](models/s3budget.qnt) | ヘッダ受信で通信枠を返してよい？ | ConnectionsBounded |

```sh
./lab run sharedread broken
./lab run admission broken
./lab run coldread broken
./lab run lifecycle broken
./lab tlc lifecycle step
```

**追加課題**　最後の題で `./lab apalache lifecycle broken 2` の手数を1ずつ増やし、初めて違反する深さを探します。次に `Safety` を `not(published and claimed)` に置き換えて再実行します。何手早く危険に気づけますか？

<details>
<summary>答え合わせ</summary>

- sharedread では残り1人でもキャンセルされます。更新前の人数が1人のときだけ停止します。
- admission では0件でも成功し得ます。期限切れをエラーとして区別します。
- coldread ではカタログ停止中の成功が反例です。この教材では問い合わせ中の稼働状態は固定です。
- lifecycle では「確保 → 公開 → 削除」の3手で公開済みデータが消えます。追加条件なら2手目で検出できます。実体の有無だけでなく削除権の所在も確認する理由です。

</details>

## 5. vmtier の実際の仕様で再現する

[原典の s3budget.qnt](https://github.com/yuuki/vmtier/blob/94667bcebbcced8ea692caede2ce7bc069d16ae7/specs/s3budget.qnt) には意図的に仕組みを外した版（ミュータント）があります。次はヘッダ受信時に枠を返す版で「開いた本文には必ず枠がある」を検査します。教材の合計数の検査より早く、次の要求を待たずに異常に気づけます。

```sh
# この作業環境には取得済み。別環境では公開リポジトリから取得する
mkdir -p .tools/upstream
curl -fsSL https://raw.githubusercontent.com/yuuki/vmtier/94667bcebbcced8ea692caede2ce7bc069d16ae7/specs/s3budget.qnt -o .tools/upstream/s3budget.qnt

node_modules/.bin/quint run .tools/upstream/s3budget.qnt \
  --main=s3budget_release_on_return --invariant=OpenBodiesHoldPermits \
  --backend=typescript --seed=42 --max-samples=100 --max-steps=20
```

次は `--main=s3budget_impl` に変えて比較します。原典では複数の試行、待ち行列、再試行も扱います。[specs の解説](https://github.com/yuuki/vmtier/blob/94667bcebbcced8ea692caede2ce7bc069d16ae7/specs/README.md) から性質名を選び、同じ名前を仕様内で探し、どの操作がその条件を壊し得るか考えてみてください。

隣の [spec/](https://github.com/yuuki/vmtier/tree/94667bcebbcced8ea692caede2ce7bc069d16ae7/spec) には、公開処理を直接 TLA+ で書いて TLC で調べる例、時刻の計算を Lean で証明する例、任意個のキーについて Veil と Lean・SMT で不変条件を示す例があります。最後の例を読む準備として、lifecycle の追加条件が「初期状態で成立する」「成立している状態からどの1手を選んでも保たれる」の両方を満たすか、修正版の各操作について紙で確認しましょう。これが帰納的に不変条件を示す考え方です。

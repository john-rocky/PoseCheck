# 作業姿勢安全判定デモアプリ 仕様書

## 概要

iPhone のカメラ映像からリアルタイムで作業者の姿勢を検出し、腰・膝・首の関節角度をもとに「安全 / 注意 / 危険」を判定する iOS デモアプリ。製造・建設・物流業界向けの労災防止ソリューションのデモンストレーション用途。

---

## 目的

- LinkedIn デモ動画用のショーケースアプリ
- 30 秒のデモ動画で「リアルタイム姿勢判定」の価値を伝える
- ストア公開は不要。シミュレータではなく実機で動作すればよい

---

## 技術スタック

| 項目 | 技術 |
|------|------|
| 言語 | Swift |
| UI フレームワーク | SwiftUI |
| 骨格検出 | Vision framework (`VNDetectHumanBodyPoseRequest`) |
| カメラ入力 | AVFoundation (`AVCaptureSession`) |
| 最低対応 OS | iOS 17.0 |
| 対応デバイス | iPhone（リアカメラ使用） |

> **注意**: ARKit の 3D body tracking は使用しない。Vision の 2D 骨格検出のみで実装する。

---

## 画面構成

### 1画面構成（カメラビュー + オーバーレイ）

```
┌─────────────────────────────────────┐
│  [リスクレベルバッジ]                  │  ← 画面上部中央
│   SAFE / CAUTION / DANGER            │
│                                      │
│                                      │
│         カメラライブビュー              │
│         (全画面表示)                   │
│                                      │
│      ┌──人物──┐                      │
│      │ 骨格線  │                      │
│      │(色変化) │  ← 52° (角度表示)    │
│      │        │                      │
│      └────────┘                      │
│                                      │
│  [腰: 52°] [膝: 85°] [首: 15°]       │  ← 画面下部：角度パネル
└─────────────────────────────────────┘
```

---

## カメラ入力仕様

### AVCaptureSession 設定

- sessionPreset: `.high`
- デバイス: リアカメラ（`.builtInWideAngleCamera`, `.back`）
- 出力: `AVCaptureVideoDataOutput`
- pixelFormatType: `kCVPixelFormatType_32BGRA`
- フレーム処理: `captureOutput(_:didOutput:from:)` デリゲートで毎フレーム処理

### フレームレート制御

- Vision のリクエストは毎フレームではなく **最大 15fps** に制限する
- 前回リクエストから 66ms 以上経過していない場合はスキップ
- これにより CPU 負荷を抑えつつリアルタイム感を維持

---

## 骨格検出仕様

### VNDetectHumanBodyPoseRequest

- 各フレームで `VNDetectHumanBodyPoseRequest` を実行
- 検出された `VNHumanBodyPoseObservation` から以下のキーポイントを取得

### 使用するキーポイント

| 用途 | キーポイント | VNHumanBodyPoseObservation.JointName |
|------|------------|--------------------------------------|
| 首の角度 | 右耳 | `.rightEar` |
| 首の角度 | 左耳 | `.leftEar` |
| 腰の角度 | 右肩 | `.rightShoulder` |
| 腰の角度 | 左肩 | `.leftShoulder` |
| 腰の角度 | 右腰 | `.rightHip` |
| 腰の角度 | 左腰 | `.leftHip` |
| 膝の角度 | 右膝 | `.rightKnee` |
| 膝の角度 | 左膝 | `.leftKnee` |
| 膝の角度 | 右足首 | `.rightAnkle` |
| 膝の角度 | 左足首 | `.leftAnkle` |

### 信頼度フィルタ

- 各キーポイントの confidence が **0.3 未満** の場合はそのポイントを無効とする
- 角度計算に必要な 3 点のうち 1 つでも無効な場合、その角度は「計測不能」として表示しない

### 左右の処理

- 左右両方のキーポイントが有効な場合は **より confidence が高いほう** を使用
- 片側だけ有効な場合はそちらを使用

---

## 角度計算ロジック

### 計算方法

3 点 A, B, C の角度（B を頂点とする角度）:

```swift
func calculateAngle(pointA: CGPoint, pointB: CGPoint, pointC: CGPoint) -> CGFloat {
    let vectorBA = CGVector(dx: pointA.x - pointB.x, dy: pointA.y - pointB.y)
    let vectorBC = CGVector(dx: pointC.x - pointB.x, dy: pointC.y - pointB.y)

    let dotProduct = vectorBA.dx * vectorBC.dx + vectorBA.dy * vectorBC.dy
    let magnitudeBA = sqrt(vectorBA.dx * vectorBA.dx + vectorBA.dy * vectorBA.dy)
    let magnitudeBC = sqrt(vectorBC.dx * vectorBC.dx + vectorBC.dy * vectorBC.dy)

    let cosAngle = dotProduct / (magnitudeBA * magnitudeBC)
    let clampedCos = max(-1, min(1, cosAngle))
    let angleRadians = acos(clampedCos)

    return angleRadians * 180 / .pi
}
```

### 各角度の定義

#### 腰の屈曲角度（最重要）

- **3点**: 肩 (shoulder) → 腰 (hip) → 膝 (knee)
- **計算**: hip を頂点として shoulder-hip-knee の角度
- **直立時**: 約 170〜180°
- **判定用の屈曲角度**: `180 - 計算結果` で「どれだけ曲がっているか」に変換

| 屈曲角度 | レベル | 色 |
|----------|--------|-----|
| 0〜20° | SAFE | 緑 `#00C853` |
| 20〜45° | CAUTION | 黄 `#FFD600` |
| 45° 以上 | DANGER | 赤 `#FF1744` |

#### 膝の屈曲角度

- **3点**: 腰 (hip) → 膝 (knee) → 足首 (ankle)
- **計算**: knee を頂点として hip-knee-ankle の角度
- **直立時**: 約 170〜180°
- **判定用の屈曲角度**: `180 - 計算結果`

| 屈曲角度 | レベル | 色 |
|----------|--------|-----|
| 0〜30° | ニュートラル | — |
| 30° 以上 | スクワット姿勢 | — |

> 膝の角度は単体では判定に使わず、腰との組み合わせ判定で使用（後述）

#### 首の前傾角度

- **2点**: 耳 (ear) と 肩 (shoulder)
- **計算**: 肩の位置を基準とした垂直線と、肩→耳ベクトルの角度差
- 具体的には shoulder から真上に向かうベクトル (0, -1) と shoulder→ear ベクトルの角度

| 前傾角度 | レベル | 色 |
|----------|--------|-----|
| 0〜20° | SAFE | 緑 |
| 20〜35° | CAUTION | 黄 |
| 35° 以上 | DANGER | 赤 |

---

## 複合判定ロジック

### 総合リスクレベルの決定

リスクスコアをポイント制で計算し、総合レベルを決定する。

```
totalScore = hipScore + kneeComboScore + neckScore
```

#### 腰スコア (hipScore)

| 条件 | スコア |
|------|--------|
| 屈曲 0〜20° | 0 |
| 屈曲 20〜45° | 2 |
| 屈曲 45° 以上 | 4 |

#### 膝との組み合わせスコア (kneeComboScore)

| 条件 | スコア | 説明 |
|------|--------|------|
| 腰 45°以上 + 膝 30°未満 | +3 | 最も危険: 膝を曲げずに腰だけで持ち上げ |
| 腰 45°以上 + 膝 30°以上 | +0 | スクワットリフト: 比較的安全 |
| 腰 20〜45° + 膝 30°未満 | +1 | やや危険 |
| その他 | +0 | — |

#### 首スコア (neckScore)

| 条件 | スコア |
|------|--------|
| 前傾 0〜20° | 0 |
| 前傾 20〜35° | 1 |
| 前傾 35° 以上 | 2 |

#### 総合リスクレベル

| totalScore | レベル | 表示 |
|-----------|--------|------|
| 0〜1 | SAFE | 緑バッジ |
| 2〜4 | CAUTION | 黄バッジ |
| 5 以上 | DANGER | 赤バッジ + 画面フラッシュ + バイブレーション |

---

## UI 仕様

### 骨格線の描画

- カメラ映像の上に `CAShapeLayer` または SwiftUI Canvas でオーバーレイ描画
- Vision の座標系（左下原点、正規化 0〜1）を画面座標に変換

#### 描画する骨格線（接続）

```
右耳 — 右肩
左耳 — 左肩
右肩 — 右腰
左肩 — 左腰
右肩 — 左肩（肩ライン）
右腰 — 左腰（腰ライン）
右腰 — 右膝
左腰 — 左膝
右膝 — 右足首
左膝 — 左足首
```

#### 骨格線の色

- 各セグメントは関連する判定結果の色で描画
- 肩→腰のライン: 腰の判定色
- 腰→膝→足首のライン: 膝の判定色
- 耳→肩のライン: 首の判定色

#### 骨格線のスタイル

- 線幅: 4pt
- 関節ポイント: 直径 10pt の円
- 半透明 (alpha 0.85) で描画

### リスクレベルバッジ

- 画面上部中央に配置
- 角丸長方形の背景 (cornerRadius: 12)
- フォント: SF Pro Bold, 24pt
- テキスト: `SAFE` / `CAUTION` / `DANGER`
- 背景色: 各レベルの色 (alpha 0.9)
- テキスト色: 白
- レベル変化時に `scaleEffect` でバウンスアニメーション (0.3秒)

### 角度数値表示

- 腰の角度: 腰のキーポイント付近に表示
- 膝の角度: 膝のキーポイント付近に表示
- 首の角度: 首（耳付近）のキーポイント付近に表示
- フォント: SF Mono Bold, 16pt
- 背景: 黒 (alpha 0.6) の角丸タグ
- テキスト色: 各判定レベルの色
- 表示形式: `52°`（整数 + 度記号）

### 角度パネル（画面下部）

- 画面下部にセミトランスペアレントのパネル
- 3つの角度をアイコン + ラベル + 数値で横並び表示

```
[腰アイコン] 腰: 52°    [膝アイコン] 膝: 85°    [首アイコン] 首: 15°
```

- 各数値の色はその部位の判定レベル色に連動
- パネル背景: 黒 (alpha 0.7), blur effect
- SFSymbols アイコン:
  - 腰: `figure.walk`
  - 膝: `figure.stand`
  - 首: `head.profile`（または類似のもの）

### DANGER 時の画面フラッシュ演出

- 総合レベルが DANGER になった瞬間のみトリガー（DANGER 継続中は繰り返さない）
- 画面全体に赤色オーバーレイ (alpha 0〜0.3〜0) を 0.4 秒で点滅
- 同時に `UIImpactFeedbackGenerator(style: .heavy)` でバイブレーション

---

## スムージング処理

### 角度のスムージング

- 過去 5 フレーム分の角度値を保持
- 表示用角度は 5 フレームの加重移動平均を使用
- 直近フレームの重みを大きくする: `[0.05, 0.1, 0.15, 0.25, 0.45]`
- 目的: 骨格検出のジッター（小刻みな振動）を抑制

### リスクレベルのヒステリシス

- レベルが上がる（安全→危険方向）場合: 即座に反映
- レベルが下がる（危険→安全方向）場合: 0.5 秒間維持してから変更
- 目的: 境界値付近でレベルがチラつくのを防ぐ

---

## プロジェクト構成

```
PoseSafetyDemo/
├── PoseSafetyDemoApp.swift          # アプリエントリーポイント
├── Models/
│   ├── PoseAnalyzer.swift           # 角度計算 + リスク判定ロジック
│   ├── AngleSmoother.swift          # スムージング処理
│   └── RiskLevel.swift              # enum: safe / caution / danger
├── Camera/
│   ├── CameraManager.swift          # AVCaptureSession 管理
│   └── PoseDetector.swift           # Vision リクエスト実行
├── Views/
│   ├── ContentView.swift            # メイン画面
│   ├── CameraPreviewView.swift      # UIViewRepresentable カメラプレビュー
│   ├── SkeletonOverlayView.swift    # 骨格線オーバーレイ描画
│   ├── RiskBadgeView.swift          # 上部バッジ
│   ├── AnglePanelView.swift         # 下部角度パネル
│   └── DangerFlashView.swift        # 赤フラッシュ演出
└── Utilities/
    └── CoordinateConverter.swift    # Vision座標 → 画面座標変換
```

---

## 座標変換

### Vision → 画面座標

Vision framework は正規化座標（左下原点、0〜1）を返す。画面表示用に変換が必要。

```swift
func convertToScreenCoordinates(
    point: VNRecognizedPoint,
    viewSize: CGSize
) -> CGPoint {
    // Vision: 左下原点 → UIKit: 左上原点（Y反転）
    let x = point.location.x * viewSize.width
    let y = (1 - point.location.y) * viewSize.height
    return CGPoint(x: x, y: y)
}
```

### カメラ映像とプレビューのアスペクト比

- AVCaptureVideoPreviewLayer の `videoGravity` を `.resizeAspectFill` に設定
- Vision の座標はカメラフレーム基準なので、プレビューの crop 領域を考慮して変換

---

## Info.plist 設定

```xml
<key>NSCameraUsageDescription</key>
<string>カメラを使用して作業姿勢の安全性を判定します</string>
```

---

## デモ撮影時の想定フロー

1. アプリを起動 → カメラビューが表示、人物がいない場合は骨格線なし
2. 人物がカメラの前に立つ → 骨格線が緑で表示、「SAFE」バッジ
3. 正しいスクワットリフト（膝を曲げて腰まっすぐ）→ 緑のまま
4. 悪いリフト（膝伸ばして腰だけ曲げる）→ 腰の骨格線が赤に変化、「DANGER」バッジ、画面フラッシュ
5. 姿勢を戻す → 0.5 秒後に緑に戻る

---

## 非機能要件

| 項目 | 要件 |
|------|------|
| フレームレート | カメラプレビューは 30fps 維持。Vision 処理は最大 15fps |
| メモリ | 200MB 以下 |
| CPU | メインスレッドをブロックしない。Vision 処理は別スレッド |
| 起動時間 | カメラプレビュー表示まで 2 秒以内 |
| エラー処理 | カメラ権限拒否時にアラート表示。人物未検出時は骨格線を非表示 |

---

## スコープ外（デモでは実装しない）

- 複数人同時検出（1人のみ対象）
- 時間軸での危険姿勢累積警告
- 判定結果のログ保存・エクスポート
- 設定画面（閾値変更など）
- ランドスケープ対応（ポートレートのみ）
- フロントカメラ対応

---

## 補足：閾値のチューニング

上記の角度閾値はREBA/RULA人間工学基準をベースにした初期値。実機で撮影テストし、以下を確認して調整すること:

- 普通に立っている状態で SAFE が安定して表示されるか
- 明らかに腰を曲げた状態で DANGER に切り替わるか
- 境界付近でチラつきが発生していないか（スムージングとヒステリシスで対応）

閾値は `PoseAnalyzer.swift` 内に定数として定義し、調整しやすくすること。

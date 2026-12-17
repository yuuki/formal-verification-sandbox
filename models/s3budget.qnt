module s3budget {
  // 通信枠は1つ。ヘッダ受信後も本文を読み終わるまで通信は続く。
  var busy: bool
  var bodies: int

  action init = all { busy' = false, bodies' = 0 }

  action start = all {
    not(busy),
    busy' = true,
    bodies' = bodies
  }
  action closeBody = all {
    bodies > 0,
    busy' = busy,
    bodies' = bodies - 1
  }

  // ヘッダ受信時に枠を返すと、本文が残っていても次の要求が入る。
  action broken = any {
    start,
    all { busy, busy' = false, bodies' = bodies + 1 },
    closeBody
  }

  // 本文も枠を使う。受信中と本文の合計で判定する。
  action step = any {
    all { bodies == 0, start },
    all { busy, busy' = false, bodies' = bodies + 1 },
    closeBody
  }

  val Safety = bodies + (if (busy) 1 else 0) <= 1
}

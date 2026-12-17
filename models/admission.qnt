module admission {
  // 全2ブロック。終了後は状態を保つ。
  var sent: int
  var result: str
  action init = all { sent' = 0, result' = "running" }

  action advance(timeoutResult: str): bool = any {
    all { result == "running", sent < 2, sent' = sent + 1, result' = result },
    all { result == "running", sent < 2, sent' = sent, result' = timeoutResult },
    all { result == "running", sent == 2, sent' = sent, result' = "ok" },
    all { result != "running", sent' = sent, result' = result }
  }
  action broken = advance("ok")
  action step = advance("error")
  val Safety = (result == "ok") implies (sent == 2)
}

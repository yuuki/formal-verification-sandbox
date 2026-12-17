module coldread {
  // キャッシュ済みの1件を検索。問い合わせ時点でカタログが停止中かもしれない。
  var available: bool
  var result: str
  action init = all {
    any { available' = true, available' = false },
    result' = "ready"
  }
  action search(trustCache: bool): bool = all {
    available' = available,
    result' = if (available or trustCache) "ok" else "error"
  }
  action broken = search(true)
  action step = search(false)
  val Safety = (result == "ok") implies available
}

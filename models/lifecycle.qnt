module lifecycle {
  // 1個の未公開オブジェクト。回収担当が確保した後、削除までに公開が割り込めるか？
  var claimed: bool
  var published: bool
  var existsInStore: bool
  action init = all { claimed' = false, published' = false, existsInStore' = true }

  action advance(checkClaim: bool): bool = any {
    all { not(published), not(claimed),
          claimed' = true, published' = published, existsInStore' = existsInStore },
    all { existsInStore, not(checkClaim and claimed),
          published' = true, claimed' = claimed, existsInStore' = existsInStore },
    all { claimed, existsInStore,
          existsInStore' = false, published' = published, claimed' = claimed },
    all { claimed' = claimed, published' = published, existsInStore' = existsInStore }
  }
  action broken = advance(false)
  action step = advance(true)
  val Safety = published implies existsInStore
}

module sharedread {
  // A と B が1つの読み込みを共有。1人ずつ待つのをやめる。
  var waiters: int
  var canceled: bool
  action init = all { waiters' = 2, canceled' = false }

  action leave(early: bool): bool = all {
    waiters > 0,
    waiters' = waiters - 1,
    canceled' = (early or waiters == 1)
  }
  action idle = all { waiters == 0, waiters' = 0, canceled' = canceled }
  action broken = any { leave(true), idle }
  action step = any { leave(false), idle }
  val Safety = canceled implies (waiters == 0)
}

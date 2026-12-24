///|
test "history JSON roundtrip is versioned and bounded" {
  let added = @app.history_add([], "alpha", 4)
  let with_beta = @app.history_add(added, "beta", 4)
  let deduped = @app.history_add(with_beta, "alpha", 4)
  assert_eq(deduped, ["alpha", "beta"])
  let encoded = @app.encode_history(deduped)
  guard @app.decode_history(encoded) is Some(snapshot) else {
    fail("expected encoded history to decode")
  }
  assert_eq(snapshot.schema_version, 1)
  assert_eq(snapshot.entries, ["alpha", "beta"])
}

///|
test "history rejects corrupt JSON and wrong schema versions" {
  assert_true(@app.decode_history("{not-json") is None)
  assert_true(
    @app.decode_history("{\"schema_version\":99,\"entries\":[\"x\"]}") is None,
  )
  assert_true(@app.decode_history("{\"schema_version\":1}") is None)
}

///|
test "history merge keeps in-flight entries ahead of loaded entries" {
  let merged = @app.history_merge(["new"], ["old", "new"], 2)
  assert_eq(merged, ["new", "old"])
  assert_eq(@app.history_add(["a"], "", 8), ["a"])
  assert_eq(@app.preview_text("  one\ntwo  ", 4), "one ...")
}

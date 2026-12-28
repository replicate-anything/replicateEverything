test_that("R and Python timeout options default to 900 seconds", {
  withr::with_options(
    list(
      replicateEverything.r_timeout = NULL,
      replicateEverything.python_timeout = NULL
    ),
    {
      expect_equal(r_run_timeout_seconds(), 900)
      expect_equal(python_run_timeout_seconds(), 900)
    }
  )
  withr::with_options(list(replicateEverything.r_timeout = 12), {
    expect_equal(r_run_timeout_seconds(), 12)
  })
})

test_that("R timeout helper stops a sleeping expression", {
  expect_error(
    with_r_run_timeout(Sys.sleep(5), timeout = 1),
    "did not finish within"
  )
  # The elapsed cap must be cleared before the timeout error is thrown,
  # otherwise later traceback / error handling can itself hit the limit.
  expect_silent(Sys.sleep(0.01))
})

test_that("R timeout helper stops a busy loop", {
  t0 <- proc.time()[["elapsed"]]
  expect_error(
    with_r_run_timeout(
      {
        deadline <- Sys.time() + 5
        while (Sys.time() < deadline) {
        }
      },
      timeout = 1
    ),
    "did not finish within"
  )
  expect_lt(proc.time()[["elapsed"]] - t0, 4)
})

test_that("Rscript timeout helper kills a sleeping child", {
  skip_if_not_installed("processx")
  rscript <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
  skip_if_not(file.exists(rscript), "Rscript not available")
  log <- tempfile(fileext = ".log")
  on.exit(unlink(log), add = TRUE)
  expect_error(
    run_processx_with_timeout(
      command = rscript,
      args = c("--vanilla", "-e", "Sys.sleep(30)"),
      timeout = 1,
      stdout = log,
      stderr = log,
      label = "R"
    ),
    "did not finish within"
  )
})

test_that("Live Run child is disabled inside a worker", {
  withr::with_options(
    list(
      replicateEverything.in_r_child = TRUE,
      replicateEverything.r_live_child = TRUE
    ),
    expect_false(r_live_child_enabled())
  )
})

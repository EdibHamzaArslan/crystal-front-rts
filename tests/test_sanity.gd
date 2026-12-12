extends TestCase
func test_math() -> void:
	assert_eq(1 + 1, 2)
func test_await_works() -> void:
	await wait_seconds(0.1)
	assert_true(true)

extends RefCounted
## ВРЕМЕННО: проверка, что CI краснеет. Не сливать.

func test_ci_probe_assert() -> String:
	assert(false, "ci probe")
	return ""

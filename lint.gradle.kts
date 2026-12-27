subprojects { tasks.matching { it.name.startsWith("lintVital") }.configureEach { enabled = false } }

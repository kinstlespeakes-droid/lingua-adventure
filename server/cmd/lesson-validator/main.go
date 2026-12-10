package main

import (
	"fmt"
	"os"

	"lingua_adventure/server/internal/course"
)

func main() {
	if len(os.Args) < 2 {
		fmt.Fprintln(os.Stderr, "usage: go run ./cmd/lesson-validator <lesson.json>")
		os.Exit(2)
	}

	path := os.Args[1]
	raw, err := os.ReadFile(path)
	if err != nil {
		fmt.Fprintf(os.Stderr, "failed to read %s: %v\n", path, err)
		os.Exit(1)
	}

	if err := course.ValidateLessonSchema(raw); err != nil {
		fmt.Fprintf(os.Stderr, "INVALID %s: %v\n", path, err)
		os.Exit(1)
	}

	fmt.Printf("VALID %s (LessonSchemaV1 passed)\n", path)
}

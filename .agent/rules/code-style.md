---
trigger: always_on
---

# Engineering Standards

We strive for high-quality, high-information, and low-maintenance code. Our standards draw heavily from engineering cultures like Stripe and AirBnB.

## 1. Naming & Clarity (The "Why")

* **Write "why" comments, not "what".**
  - **Good:** `// Retry request in case of transient network failure`
  - **Bad:** `// Retry request`
  - Comments should capture the author's intent or business context. Code explains the *how*.

* **Evocative Naming.**
  - Minimize time-to-understanding. `fetch_user_by_email` is better than `get_data`.
  - **Avoid obscure acronyms** and ambiguous abbreviations.
  - Brevity is nice-to-have, but understanding is a must.

* **Named Parameters.**
  - Use named parameters (or options objects in JS) to prevent "boolean blindness" and positional errors.
  - Exception: Functions with a single, obvious argument (e.g., `sq(x)`).

* **TODOs must suffer.**
  - TODOs should contain the seeds of their own destruction: a specific owner and a date.
  - Format: `# @TODO(person, YYYY-MM-DD): description`

## 2. Reliability & Safety (The "Fail Fast")

* **Fail Fast & Explicitly.**
  - Use language features to lock down impossible cases.
  - Preclude nil/null values where possible.
  - Use **Exhaustiveness Checking** (e.g., in `case` or `switch` statements).

* **Strong & Precise Typing.**
  - Avoid `any` or loose types. The type checker needs even private methods to be typed to do its job.
  - Minimize nullable types.

* **Avoid Coincidences.**
  - Don't rely on code that "just happens" to work today (e.g., relying on implicit ordering).
  - Use Enums instead of booleans/strings for state.

## 3. Architecture & Design (Stripe Style)

* **Design for Idempotency.**
  - Assume any network call can fail or be retried. APIs should generally be safe to retry.

* **Abstraction Boundaries.**
  - **When in doubt, leave it out.** Abstractions should err on the side of exposing less functionality.
  - Making things public is easy; making them private again is hard.

* **Focus on Today.**
  - Don't code up hypothetical features. YAGNI (You Ain't Gonna Need It).
  - Build for the current requirements, but use techniques that allow easy evolution (e.g., proper encapsulation).



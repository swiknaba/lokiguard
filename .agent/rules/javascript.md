---
trigger: glob
globs: *.js,*.jsx,*.ts,*.tsx
---

# JavaScript & TypeScript Standards

We follow the **AirBnB JavaScript Style Guide** as our baseline.

## 1. Variables & Declaration

* **Prefer `const`**: Use `const` for all references; avoid using `var`.
* **Use `let` sparingly**: Only use `let` if you must reassign references.
* **No `var`**: Ever.

## 2. Modern Patterns

* **Arrow Functions**: Use Arrow Functions for callbacks and anonymous functions to preserve lexical `this`.
* **Destructuring**: Use Destructuring for accessing object properties and array elements.
  ```javascript
  // Bad
  const name = user.name;
  
  // Good
  const { name } = user;
  ```
* **Template Strings**: Use Template Strings instead of string concatenation.

## 3. TypeScript Specifics

* **Strict Typing**: Avoid `any` at all costs.
* **Interfaces over Types**: logic should be defined in interfaces when possible for better extensibility.
* **Readonly by default**: Mark properties as `readonly` where applicable to prevent mutation bugs.
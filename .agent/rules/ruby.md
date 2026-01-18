---
trigger: glob
globs: *.rb
---

# Ruby
We use Ruby as language of choice for backend applications.

## 1. Standards
* **Style Guide**: We follow the **RuboCop** standard configuration.
* **Type Checking**: We use **Sorbet** (https://github.com/sorbet/sorbet) for type safety.
* **Framework**: We use **Kirei** (https://github.com/swiknaba/kirei) for RESTful APIs.
* **Version**: `ruby 4.0.0`

## 2. Naming & Style
* **Snake Case**: Use `snake_case` for methods and variables.
* **Camel Case**: Use `CamelCase` for classes and modules.
* **Predicates**: Method names returning booleans should end in `?` (e.g., `valid?`).
* **Bang Methods**: Methods that modify the object in place or raise exceptions should end in `!` (e.g., `save!`).
* **Strings**: Always use double quotes


## Every Ruby file must include magic comments:

```ruby
# typed: strict
# frozen_string_literal: true
```

## Service Objects

* Single class-level method: `.call`
* Should be stateless (unless state is needed)
* Avoid single-line private methods that are only used once or twice. They make the code jumpy and harder to read without providing true abstraction benefits. Only extract simple methods if they are strictly required for DRY (Don't Repeat Yourself) purposes.


Example:

 ```ruby
 # typed: strict
 # frozen_string_literal: true

 class MyService
   extend T::Sig

   sig { params(input: String).returns(SomeResultType) }
   def self.call(input)
     # implementation
   end

  # Private helper methods
  private_class_method def self.helper_method
    # ...
  end
 end
 ```

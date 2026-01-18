---
description: Run linter (rubocop) and type checks (Sorbet) for Ruby
---

# Ruby

this applies to ruby files, i.e. our backend projects.

## check type safety (Sorbet)

```
bundle exec spoom srb tc
```


## style guide check (Rubocop)

```
bundle exec rubocop --parallel --ignore-unrecognized-cops
```

auto-correct via:

```
bundle exec rubocop -a "path/to/offending-file.rb"
```

note: use lower-case "-a" flag for safe fixing.
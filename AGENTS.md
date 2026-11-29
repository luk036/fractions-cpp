# AGENTS.md - Agentic Coding Guidelines for fractions-cpp

This file provides context for agentic coding agents operating in this repository.

## Project Overview

- **Language**: C++ (header-only library with optional source)
- **C++ Standard**: C++11 (primary), C++17 (tests)
- **Build System**: CMake (3.14-3.22) + xmake
- **Test Framework**: doctest

## Build Commands

### Building the Library

```bash
# Using CMake
cmake -B build
cmake --build build

# Using xmake
xmake
```

### Build with xmake

`xmake.lua` mirrors the CMake targets and options.

```bash
xmake f -m release -y                  # configure
xmake -y                              # build
xmake test -v                         # run the doctest suite

xmake f -m release -y --benchmarks=y  # also build every bench/*.cpp
xmake install -y -o staging           # install headers, library, CMake files
```

### Running Tests

```bash
# Using CMake (recommended)
cmake -B build
cmake --build build
ctest --test-dir build --output-on-failure

# Or run the test executable directly
./build/FractionsTests

# Run a single test case
./build/FractionsTests -tc="ExtFraction<int> add"

# Using xmake
xmake test
```

### Code Formatting

```bash
# Check formatting (CMake, requires clang-format and cmake-format)
cmake -B build
cmake --build build --target format

# Apply formatting fixes
cmake --build build --target fix-format

# Also supports direct clang-format:
clang-format -i --style=file source/*.cpp
```

### Additional Build Options

```bash
# Code coverage (GCC/Clang, requires gcovr)
cmake -B build -DFRACTIONS_ENABLE_COVERAGE=1
cmake --build build --target coverage

# clang-tidy static analysis
cmake -B build -DFRACTIONS_ENABLE_CLANG_TIDY=ON
cmake --build build --target clang-tidy

# Benchmarks (nanobench)
cmake -B build -DFRACTIONS_BUILD_BENCHMARKS=ON

# Doxygen documentation
cmake -B build -DFRACTIONS_BUILD_DOCS=ON
cmake --build build --target GenerateDocs

# Skip tests
cmake -B build -DFRACTIONS_BUILD_TESTS=OFF
```

## Code Style Guidelines

### Formatting (`.clang-format`)

- **Based On**: Google
- **Column Limit**: 100 characters
- **Indent Width**: 4 spaces
- **Brace Breaking**: Attach
- **Namespace Indentation**: All

### Naming Conventions

- **Classes/Types**: `PascalCase` (e.g., `Fraction`, `ExtFraction`)
- **Functions**: `PascalCase` (e.g., `normalize()`, `gcd_recur()`)
- **Member variables**: `_camelCase` with leading underscore (e.g., `_numer`, `_denom`)
- **Constants**: `SCREAMING_SNAKE_CASE`
- **Templates**: `PascalCase` with single letter fallback (e.g., `template<typename T>`)

### Imports and Includes

- Use `#include <fractions/fractions.hpp>` for the main library
- Use `#include <fractions/extfractions.hpp>` for extended functionality
- STL headers: `#include <type_traits>`, `#include <utility>`, etc.
- External libs: `#include <fmt/format.h>`, `#include <spdlog/spdlog.h>`

### Code Patterns

**Header guards**: Use `#pragma once`

**_constexpr handling**:
```cpp
#if __cpp_constexpr >= 201304
#    define CONSTEXPR14 constexpr
#else
#    define CONSTEXPR14 inline
#endif
```

**SFINAE for overloads**:
```cpp
template <typename T> auto abs(const T& val_a) ->
    typename std::enable_if<std::is_unsigned<T>::value, T>::type { ... }
```

> ⚠️ Exception: `gcd` / `gcd_recur` must **not** be function templates. Use concrete
> non-template overloads so the compiler can unroll the recursion — see
> [GCD Implementation (Performance-Critical)](#gcd-implementation-performance-critical).

**Member initialization** (prefer in-class initializers):
```cpp
CONSTEXPR14 Fraction() : _numer(0), _denom(1) {}
```

**Friend operators** (for mixed-type comparisons):
```cpp
friend CONSTEXPR14 auto operator==(const Fraction& lhs, const T& rhs) -> bool { ... }
```

**Stream output**:
```cpp
template <typename Stream>
friend auto operator<<(Stream& out_stream, const Fraction& frac) -> Stream& {
    out_stream << "(" << frac.numer() << "/" << frac.denom() << ")";
    return out_stream;
}
```

### Error Handling

- **No exceptions**: This library uses assertions and return values
- **Division by zero**: Handled specially (0/0 = 0/1 allowed)
- Use `CHECK()` and `CHECK_EQ()` from doctest for test assertions
- Never use `try/catch` - this is a header-only math library

### Documentation

- Use Doxygen-style comments with `@`, `@file`, `@tparam`, etc.
- Include ASCII diagrams in docstrings for math operations:
```cpp
/**
 * @verbatim
 *    a     c     a*d + b*c
 *   --- + --- = ---------
 *    b     d       b*d
 * @endverbatim
 */
```

## Test Structure

### Test File Organization

- Located in `test/source/`
- Main test file: `test_frac.cpp`
- Extended tests: `test_frac_extended.cpp`, `test_pyfractions.cpp`
- Comprehensive: `test_frac_comprehensive.cpp`, `test_coverage_gaps.cpp`
- Property-based: `test_frac_property.cpp`

### Test Patterns

```cpp
#include <doctest/doctest.h>

TEST_CASE("Fraction<int> operation") {
    const auto a = Fraction<int>{3, 4};
    const auto b = Fraction<int>{5, 6};
    CHECK_EQ(a + b, Fraction<int>{19, 12});
}
```

### Running Specific Tests

```bash
# Run tests matching a pattern
./build/FractionsTests -tc="*add*"

# List all test cases
./build/FractionsTests -ltc

# Exit after first failure
./build/FractionsTests -eaf
```

## Library Structure

```
include/fractions/
  fractions.hpp      - Core Fraction template
  extfractions.hpp  - Extended functionality
  pyfractions.hpp  - Python-compatible interface

source/
  (empty - header-only library)

test/source/
  test_frac.cpp    - Basic tests
```

## Key Implementation Details

### Normalization

Always normalize after construction/operations:
- Denominator must be positive
- Numerator and denominator must be coprime

### Zero Denominator Handling

This library ALLOWS zero denominators:
- `0/0` = `0/1` (identity)
- `n/0` = infinity representation (keeps numerator sign)
- Division by zero returns zero numerator with denominator 1

### Arithmetic Operations

- Use cross-multiplication for comparison: `a/b < c/d` → `a*d < b*c`
- LCM for addition: `(a*lcm(b,d)/b) + (c*lcm(b,d)/d)`
- GCD reduction for simplification

### GCD Implementation (Performance-Critical)

`gcd` / `gcd_recur` must be **non-template overloads**, never function templates.

A recursive *function template* such as `gcd_recur(const Mn&, const Mn&)` has a
dependently-typed recursive call, so the optimizer sees an ordinary call instead of a
self-loop. It therefore cannot inline or partially unroll the `%` chain, and every
normalization / reduction / comparison pays for real function calls.

**Rules:**

- Define one overload per integer type: `int`, `unsigned int`, `long`, `unsigned long`,
  **`long long`**, **`unsigned long long`**. The 64-bit signed/unsigned overloads are
  required so that `int64_t` resolves on Windows (LLP64, where `int64_t` is `long long`)
  as well as on Linux/macOS.
- Keep `gcd_recur` and `gcd` as **free functions** — in `namespace fractions` for
  `fractions.hpp`, and in `namespace fractions::detail` for `pyfractions.hpp`. In
  `pyfractions.hpp` the class calls `detail::gcd(a, b)`; do **not** make gcd a member of
  the `Fraction` class template.
- `pyfractions.hpp`'s gcd must be **structurally identical** to `fractions.hpp`'s
  (same bodies, same overload set) so both benefit from identical inlining.
- `Fraction` is declared `template <typename T = int64_t> struct Fraction`.

**Correct** (concrete overloads, unrollable):
```cpp
CONSTEXPR14 auto gcd_recur(long long _m, long long _n) -> long long {
    if (_n == 0) {
        return abs(_m);
    }
    return gcd_recur(_n, _m % _n);  // concrete self-call -> optimizer can unroll
}

CONSTEXPR14 auto gcd(long long _m, long long _n) -> long long {
    if (_m == 0) {
        return abs(_n);
    }
    return gcd_recur(_m, _n);
}
```

**Wrong** (function template, not unrollable — do not use):
```cpp
template <typename T>
CONSTEXPR14 auto gcd_recur(const T& _m, const T& _n) -> T { ... }
```

**Verification:** compiling a `Fraction<long long>` construction with `g++ -O3` should emit
**0 call instructions to gcd** and only a handful of `idivq` (partial unroll) in the
assembly. If you see recursive `call` instructions, the overload/inlining was lost.

## Dependencies

- **fmt** (12.1.0) - String formatting
- **spdlog** (1.17.0) - Logging (optional)
- **doctest** (2.5.2) - Testing framework
- **RapidCheck** (master) - Property-based testing (tests only)

## Git Workflow

- Branches: `main` for releases, feature branches for development
- Commits: Conventional commit messages
- Never commit build artifacts or files in `build/` directory
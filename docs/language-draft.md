# Tree language draft (v0.2 proposal)

This document is a concrete first-pass language contract for feedback. The grammar and sample programs are design artifacts; they are **not yet parsed by the current arithmetic-only console executable**.

## Design principles

1. Every runtime value is a node. A node may own named child nodes; functions and properties are also child nodes.
2. A path such as `Root.math.add` walks child nodes from left to right. `.name`, `.value`, and `.address` are reserved node properties.
3. `=` assigns. A numeric RHS copies its binary64 value. A non-number RHS stores a reference to the RHS node; it does not implicitly copy the entire subtree.
4. There are no alphabetic control-flow keywords. Punctuation supplies assignment, invocation, branching, loops, return, and break.
5. A top-level expression result is displayed by the console. There is no language-level `print` keyword in this draft.

## Values and literals

- Bare decimal literals are IEEE-754 binary64 numbers: `0`, `-2.5`, `1e3`.
- `"text"`, `'text'`, and `` `text` `` are strings. Quotes always make a string literal, even if its contents look numeric.
- Arithmetic operators `+ - * /` accept numbers. A string participates only after an explicit runtime conversion rule is agreed; v0.2 does not silently convert it.
- An uninitialized/missing node has the empty value. Reading a missing function argument yields empty rather than an error.
- Comparison operators proposed: `== != < <= > >=`. A comparison evaluates to numeric `1` or `0`.

## Statements and blocks

Statements end at `;` or a line break. A block is `{ statement ... }`. Whitespace is insignificant outside quoted strings. A block's last expression is its default result; absent one, the result is empty.

```tree
counter = 0;
Root.counter = counter;
```

Each assignment evaluates its RHS before updating the LHS. A dotted LHS resolves all but its final component as the parent node, then creates or updates the final child.

## Functions and calls

Definition form follows the requested shape:

```tree
sum = ({ ~!~ a + b; }, a, b);
sum(2, 3)
```

The first tuple item is the body block; remaining items are parameter names. Calls create a child scope under the function-call node, bind positional arguments in order, and evaluate the body. Missing arguments are empty; extra arguments are available in a proposed `.arguments` child list. Function result is the value following `~!~`; falling off the end returns the block's last expression or empty.

A function can be stored as a child of another node and called through a dotted path, e.g. `Root.math.sum(2, 3)`. Recursive calls are intended, subject to a runtime call-depth limit.

## Return and break

- `~!~ expression;` returns from the current function. `~!~;` returns empty.
- `!~;` exits the nearest enclosing loop. It is an error outside a loop.
- Both are control-flow signals propagated through nested blocks; a switch does not consume `!~`.

## Switch draft

```tree
(score) ?
  0: { "zero"; };
  1: { "one"; };
  : { "other"; };
```

The selector is evaluated once. Case labels are evaluated in source order; the first equal label runs. `:{...}` is the optional default. No implicit fallthrough: only one case body executes. No matching case and no default yields empty. The quoted result values above are strings; a console host can display string values once string output is implemented.

## Loop draft

```tree
(i = 0; i < 10; i = i + 1) {
  (i == 5) ? : { !~; };
  i * 2;
}
```

The three header expressions are initializer, condition, and step. Initialization runs once; condition is checked before each iteration; step runs after the body unless `!~` exits. Empty condition means true. `~!~` inside a loop returns from the enclosing function. A configurable iteration limit is recommended to keep interactive sessions responsive.

## Project startup

The host derives `<project-name>.treeproj.json` from the program/project identity. Proposed configuration:

```json
{
  "ProjectStart": "Root.tree.Main",
  "MainArguments": []
}
```

Missing/empty `ProjectStart` defaults to `Root.tree.Main`. `MainArguments` defaults to `[]` and supplies positional values to the entry function. Startup loads the root tree, resolves the dotted entry path, and calls it. This draft uses JSON strings/numbers/booleans/null as host values; object/array-to-node mapping still needs feedback.

## Node address and storage

- Every object is a node, and non-number children are stored in the node arena; their parent stores a reference to the child's start address.
- `.address` is a relative virtual address (RVA) from the loaded executable image base for image-backed nodes. Dynamically allocated runtime nodes have no stable executable RVA; in this draft their `.address` is a runtime-arena-relative offset with the high bit set, so it cannot be confused with an image RVA. This distinction needs review before implementation.
- `.value` reads/writes the node's primitive value. `.name` returns the node's name as a string. Reserved properties are read-only unless explicitly stated later.

## Console draft

Interactive mode evaluates one complete statement/block per input line; multiline blocks are accumulated until braces balance. Successful top-level values are printed by the host. `:quit` is a console command, not part of Tree source syntax. File mode loads and runs the configured project entry.

## Current implementation status

The repository currently implements only a numeric expression REPL (`+ - * /`, parentheses, unary signs). This proposal intentionally settles semantics for later parser/runtime work; assignment, nodes, functions, switch, loops, return/break, string values, and project startup are not yet executable language features.
